package com.aidex.aidex_flutter;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.pm.ServiceInfo;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;

import java.io.Serializable;
import java.lang.reflect.Method;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;

import org.json.JSONException;
import org.json.JSONObject;

public final class GlucoseLiveUpdateService extends Service {
  private static final String BRAND_NAME = "OpenGlucose";
  static final String ACTION_UPSERT =
      "com.aidex.aidex_flutter.action.UPSERT_LIVE_UPDATE";
  static final String ACTION_END =
      "com.aidex.aidex_flutter.action.END_LIVE_UPDATE";
  static final String PREFS_NAME = "glucose_live_update";
  static final String PREF_BACKGROUND_SENSOR = "background_sensor_name";
  static final String PREF_BACKGROUND_SERIAL = "background_sensor_serial";
  static final String PREF_SENSITIVE_LOCK_SCREEN_OPT_IN =
      "sensitive_lock_screen_opt_in";

  private static final String CHANNEL_ID = "glucose_live_updates";
  static final String PREF_LAST_PAYLOAD = "last_payload";
  private static final String EXTRA_PAYLOAD = "payload";
  static final int NOTIFICATION_ID = 64102;
  private static final int COLOR_TEAL = 0xFF2E7D74;

  private final Handler expiryHandler = new Handler(Looper.getMainLooper());
  private final Runnable expiry = this::redactCurrentReading;
  private long expiresAtMillis;
  // Recreated from the resolved app language on every update, including service restarts.
  private Context strings;
  private final BroadcastReceiver clockReceiver = new BroadcastReceiver() {
    @Override
    public void onReceive(Context context, Intent intent) {
      // Handler delays use uptime and pause during deep sleep. Check the
      // wall clock on wake and invalidate the reading on any clock change.
      if (expiresAtMillis == 0) return;
      final long remaining = expiresAtMillis - System.currentTimeMillis();
      if (Intent.ACTION_TIME_CHANGED.equals(intent.getAction()) || remaining <= 0) {
        redactCurrentReading();
      } else {
        expiryHandler.removeCallbacks(expiry);
        expiryHandler.postDelayed(expiry, remaining);
      }
    }
  };

  /** Translate semantic states only. A translated stage label is never a protocol state. */
  private String fallbackDetail(
      String stageCode, boolean isWarmup, String lastReadingText, boolean isStale) {
    if (isWarmup) return strings.getString(R.string.live_sensor_warming_up);
    if (isStale) return strings.getString(R.string.live_stale);
    if (lastReadingText != null && !"--".equals(lastReadingText) && !lastReadingText.isEmpty()) {
      return strings.getString(R.string.live_updated, lastReadingText);
    }
    if ("error".equals(stageCode)) return strings.getString(R.string.live_error);
    if ("progress".equals(stageCode)) return strings.getString(R.string.live_connecting);
    if ("live".equals(stageCode)) return strings.getString(R.string.live_waiting_for_glucose);
    return strings.getString(R.string.live_waiting_for_sensor);
  }

  @Override
  public void onCreate() {
    super.onCreate();
    final IntentFilter filter = new IntentFilter(Intent.ACTION_SCREEN_ON);
    filter.addAction(Intent.ACTION_TIME_CHANGED);
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
      registerReceiver(clockReceiver, filter, Context.RECEIVER_NOT_EXPORTED);
    } else {
      registerReceiver(clockReceiver, filter);
    }
  }

  @Override
  public void onDestroy() {
    cancelExpiry();
    unregisterReceiver(clockReceiver);
    super.onDestroy();
  }

  private void cancelExpiry() {
    expiryHandler.removeCallbacks(expiry);
    expiresAtMillis = 0;
  }

  private void redactCurrentReading() {
    if (expiresAtMillis == 0) return;
    cancelExpiry();
    // Maintain the foreground service without retaining any glucose content.
    final NotificationManager manager = getSystemService(NotificationManager.class);
    if (manager != null) {
      try {
        manager.notify(
            NOTIFICATION_ID,
            buildGenericRedactedNotification(strings, CHANNEL_ID, buildLaunchIntent()));
        return;
      } catch (SecurityException denied) {
        // Notification permission can change while the app is in the background.
      }
    }
    stopForegroundCompat();
    stopSelf();
  }

  @Override
  public int onStartCommand(Intent intent, int flags, int startId) {
    cancelExpiry();
    if (intent != null && ACTION_END.equals(intent.getAction())) {
      clearPersistedPayload(this);
      stopForegroundCompat();
      stopSelf();
      return START_NOT_STICKY;
    }

    final boolean freshIntent =
        intent != null && ACTION_UPSERT.equals(intent.getAction())
            && (flags & (START_FLAG_REDELIVERY | START_FLAG_RETRY)) == 0;
    Map<String, Object> payload = freshIntent ? payloadFromIntent(intent) : Collections.emptyMap();
    if (payload.isEmpty()) {
      payload = loadPersistedPayload();
    }
    if (payload.isEmpty()) {
      payload = buildFallbackPayload();
    }
    if (payload.isEmpty()) {
      stopForegroundCompat();
      stopSelf();
      return START_NOT_STICKY;
    }

    strings = NativeStrings.inLanguage(this, NativeLanguage.fromPayload(payload));
    ensureNotificationChannel();

    if (!persistPayload(this, payload)) {
      stopForegroundCompat();
      stopSelf();
      return START_NOT_STICKY;
    }
    final long now = System.currentTimeMillis();
    final long remaining = LiveReadingPolicy.remainingMillis(payload, now);
    if (remaining > 0 && sensitiveContentEnabled(this)) {
      expiresAtMillis = now + remaining;
      expiryHandler.postDelayed(expiry, remaining);
      startForegroundCompat(buildNotification(payload, remaining));
    } else {
      startForegroundCompat(buildRedactedNotification(payload));
    }
    return START_STICKY;
  }

  @Override
  public IBinder onBind(Intent intent) {
    return null;
  }

  static HashMap<String, Object> sanitizePayload(Map<?, ?> rawPayload) {
    final HashMap<String, Object> payload = new HashMap<>();
    for (Map.Entry<?, ?> entry : rawPayload.entrySet()) {
      if (entry.getKey() == null || entry.getValue() == null) {
        continue;
      }
      final Object value = entry.getValue();
      if (value instanceof String || value instanceof Number || value instanceof Boolean) {
        payload.put(entry.getKey().toString(), value);
      }
    }
    return payload;
  }

  private void startForegroundCompat(Notification notification) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
      startForeground(
          NOTIFICATION_ID,
          notification,
          ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE);
      return;
    }
    startForeground(NOTIFICATION_ID, notification);
  }

  private void stopForegroundCompat() {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
      stopForeground(STOP_FOREGROUND_REMOVE);
      return;
    }
    stopForeground(true);
  }

  private Notification buildNotification(Map<String, Object> payload, long remainingMillis) {
    final NativeLanguage language = NativeLanguage.fromPayload(payload);
    final String valueText = language.displayNumber(stringValue(payload, "valueText", "--"));
    final String unitText = stringValue(payload, "unitText", "mg/dL");
    final String detailText = stringValue(payload, "detailText", "");
    final String stageCode = stringValue(payload, "stageCode", "pending");
    final String lastReadingText = stringValue(payload, "lastReadingText", "--");
    final String trendSymbol = stringValue(payload, "trendSymbol", "");
    final String deltaText = language.displayNumber(stringValue(payload, "deltaText", ""));
    final boolean isWarmup = booleanValue(payload, "isWarmup");
    final boolean isStale = booleanValue(payload, "isStale");
    final Integer warmupMinutes = LiveReadingPolicy.validatedWarmupMinutes(payload);

    // Fail closed until the reviewed Flutter settings flow records consent.
    final SharedPreferences preferences = getSharedPreferences(PREFS_NAME, MODE_PRIVATE);
    if (!preferences.getBoolean(PREF_SENSITIVE_LOCK_SCREEN_OPT_IN, false)) {
      return buildRedactedNotification(payload);
    }

    final boolean hasValue =
        !isWarmup
            && !isStale
            && valueText != null
            && !"--".equals(valueText)
            && !valueText.isEmpty();
    final String title =
        warmupMinutes != null
            ? strings.getString(R.string.live_minutes, warmupMinutes)
            : hasValue ? valueText + " " + unitText : BRAND_NAME;
    final String text =
        !isStale && detailText != null && !detailText.isEmpty()
            ? detailText
            : fallbackDetail(stageCode, isWarmup, lastReadingText, isStale);
    final String subText = BRAND_NAME;
    final String bigText = buildBigText(BRAND_NAME, text, trendSymbol, deltaText);
    final Notification publicVersion = buildRedactedNotification(payload);

    final Notification.Builder builder;
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      builder = new Notification.Builder(this, CHANNEL_ID);
    } else {
      builder = new Notification.Builder(this);
    }
    builder
        .setSmallIcon(R.drawable.ic_glucose_notification)
        .setContentTitle(title)
        .setContentText(text)
        .setSubText(subText)
        .setStyle(new Notification.BigTextStyle().bigText(bigText))
        .setContentIntent(buildLaunchIntent())
        .setCategory(Notification.CATEGORY_STATUS)
        .setVisibility(Notification.VISIBILITY_PRIVATE)
        .setPublicVersion(publicVersion)
        .setTimeoutAfter(remainingMillis)
        .setOngoing(true)
        .setOnlyAlertOnce(true)
        .setShowWhen(false)
        .setColor(COLOR_TEAL);

    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
      builder.setPriority(Notification.PRIORITY_LOW);
    }

    requestImmediateForeground(builder);
    requestPromotedOngoing(builder);
    return builder.build();
  }

  /**
   * The lock-screen-safe version intentionally contains no glucose value,
   * sensor name, serial, trend, timestamp, or diagnostic detail. Android uses
   * it whenever notification content is hidden on the lock screen.
   */
  static Notification buildRedactedNotificationForTest(
      Context context, String channelId, PendingIntent contentIntent, String stageLabel) {
    return buildGenericRedactedNotification(
        NativeStrings.inLanguage(context, NativeLanguage.ENGLISH), channelId, contentIntent);
  }

  private static Notification buildGenericRedactedNotification(
      Context strings, String channelId, PendingIntent contentIntent) {
    final Notification.Builder builder;
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      builder = new Notification.Builder(strings, channelId);
    } else {
      builder = new Notification.Builder(strings);
    }
    return builder
        .setSmallIcon(R.drawable.ic_glucose_notification)
        .setContentTitle(BRAND_NAME)
        .setContentText(strings.getString(R.string.live_open_app))
        .setSubText(BRAND_NAME)
        .setContentIntent(contentIntent)
        .setCategory(Notification.CATEGORY_STATUS)
        .setVisibility(Notification.VISIBILITY_PUBLIC)
        .setOngoing(true)
        .setOnlyAlertOnce(true)
        .setShowWhen(false)
        .setColor(COLOR_TEAL)
        .build();
  }

  private Notification buildRedactedNotification(Map<String, Object> payload) {
    final Integer remainingMinutes = LiveReadingPolicy.validatedWarmupMinutes(payload);
    if (remainingMinutes != null) {
      final Notification.Builder builder;
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        builder = new Notification.Builder(this, CHANNEL_ID);
      } else {
        builder = new Notification.Builder(this);
      }
      return builder
          .setSmallIcon(R.drawable.ic_glucose_notification)
          .setContentTitle(strings.getString(R.string.live_minutes, remainingMinutes))
          .setContentText(strings.getString(R.string.live_sensor_warming_up))
          .setSubText(BRAND_NAME)
          .setContentIntent(buildLaunchIntent())
          .setCategory(Notification.CATEGORY_STATUS)
          .setVisibility(Notification.VISIBILITY_PUBLIC)
          .setOngoing(true)
          .setOnlyAlertOnce(true)
          .setShowWhen(false)
          .setColor(COLOR_TEAL)
          .build();
    }
    return buildGenericRedactedNotification(strings, CHANNEL_ID, buildLaunchIntent());
  }

  private PendingIntent buildLaunchIntent() {
    final Intent launchIntent = getPackageManager().getLaunchIntentForPackage(getPackageName());
    if (launchIntent == null) {
      return null;
    }
    launchIntent.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
    final int flags;
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
      flags = PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE;
    } else {
      flags = PendingIntent.FLAG_UPDATE_CURRENT;
    }
    return PendingIntent.getActivity(this, 0, launchIntent, flags);
  }

  private void ensureNotificationChannel() {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
      return;
    }
    final NotificationManager manager =
        (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
    if (manager == null) {
      return;
    }
    NotificationChannel channel = manager.getNotificationChannel(CHANNEL_ID);
    if (channel == null) {
      channel =
          new NotificationChannel(
              CHANNEL_ID,
              strings.getString(R.string.live_channel_name),
              NotificationManager.IMPORTANCE_LOW);
    } else {
      // Android keeps a channel's delivery behavior under user control, while
      // its app-provided name and description can follow a language change.
      channel.setName(strings.getString(R.string.live_channel_name));
    }
    channel.setDescription(strings.getString(R.string.live_channel_description));
    channel.setShowBadge(false);
    manager.createNotificationChannel(channel);
  }

  private void requestPromotedOngoing(Notification.Builder builder) {
    tryInvoke(builder, "setRequestPromotedOngoing", new Class<?>[] {boolean.class}, true);
  }

  private void requestImmediateForeground(Notification.Builder builder) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
      return;
    }
    tryInvoke(
        builder,
        "setForegroundServiceBehavior",
        new Class<?>[] {int.class},
        Notification.FOREGROUND_SERVICE_IMMEDIATE);
  }

  private void tryInvoke(
      Notification.Builder builder, String methodName, Class<?>[] argumentTypes, Object argument) {
    try {
      final Method method = builder.getClass().getMethod(methodName, argumentTypes);
      method.invoke(builder, argument);
    } catch (Exception ignored) {
    }
  }

  private Map<String, Object> payloadFromIntent(Intent intent) {
    if (intent == null) {
      return Collections.emptyMap();
    }
    final Serializable extra = intent.getSerializableExtra(EXTRA_PAYLOAD);
    if (!(extra instanceof HashMap<?, ?>)) {
      return Collections.emptyMap();
    }
    return sanitizePayload((HashMap<?, ?>) extra);
  }

  static boolean persistPayload(Context context, Map<String, Object> payload) {
    final SharedPreferences preferences =
        context.getSharedPreferences(PREFS_NAME, MODE_PRIVATE);
    return preferences
        .edit()
        .putString(
            PREF_LAST_PAYLOAD, new JSONObject(LiveReadingPolicy.restartPayload(payload)).toString())
        .commit();
  }

  private Map<String, Object> loadPersistedPayload() {
    final SharedPreferences preferences = getSharedPreferences(PREFS_NAME, MODE_PRIVATE);
    final String rawPayload = preferences.getString(PREF_LAST_PAYLOAD, null);
    if (rawPayload == null || rawPayload.isEmpty()) {
      return Collections.emptyMap();
    }
    try {
      // Legacy versions cached the full notification. Never replay it.
      final String language = new JSONObject(rawPayload).optString("languageCode", "en");
      return LiveReadingPolicy.restartPayload(Collections.singletonMap("languageCode", language));
    } catch (JSONException ignored) {
      return Collections.emptyMap();
    }
  }

  private Map<String, Object> buildFallbackPayload() {
    final SharedPreferences preferences = getSharedPreferences(PREFS_NAME, MODE_PRIVATE);
    final String configuredSensorName = preferences.getString(PREF_BACKGROUND_SENSOR, null);
    if (configuredSensorName == null || configuredSensorName.isEmpty()) {
      return Collections.emptyMap();
    }
    // Without a current reading, only the language is needed for the redacted notification.
    return Collections.singletonMap(
        "languageCode", NativeStrings.preferredLanguage(this).locale.getLanguage());
  }

  static boolean clearPersistedPayload(Context context) {
    final SharedPreferences preferences =
        context.getSharedPreferences(PREFS_NAME, MODE_PRIVATE);
    return preferences.edit().remove(PREF_LAST_PAYLOAD).commit();
  }

  static boolean sensitiveContentEnabled(Context context) {
    return context
        .getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        .getBoolean(PREF_SENSITIVE_LOCK_SCREEN_OPT_IN, false);
  }

  static boolean setSensitiveContentEnabled(Context context, boolean enabled) {
    return context
        .getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        .edit()
        .putBoolean(PREF_SENSITIVE_LOCK_SCREEN_OPT_IN, enabled)
        .commit();
  }

  static boolean hasPersistedPayload(Context context) {
    final String payload = context
        .getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        .getString(PREF_LAST_PAYLOAD, null);
    return payload != null && !payload.isEmpty();
  }

  private String buildBigText(
      String brandName, String detailText, String trendSymbol, String deltaText) {
    final StringBuilder builder = new StringBuilder(brandName);
    if (detailText != null && !detailText.isEmpty()) {
      builder.append(" • ").append(detailText);
    }
    if ((trendSymbol != null && !trendSymbol.isEmpty())
        || (deltaText != null && !deltaText.isEmpty())) {
      builder.append(" • ");
      if (trendSymbol != null && !trendSymbol.isEmpty()) {
        builder.append(trendSymbol).append(' ');
      }
      if (deltaText != null && !deltaText.isEmpty()) {
        builder.append(deltaText);
      } else if (builder.charAt(builder.length() - 1) == ' ') {
        builder.deleteCharAt(builder.length() - 1);
      }
    }
    return builder.toString();
  }

  private static String stringValue(
      Map<String, Object> payload, String key, String fallback) {
    final Object value = payload.get(key);
    if (value == null) {
      return fallback;
    }
    final String text = value.toString().trim();
    return text.isEmpty() ? fallback : text;
  }

  private static boolean booleanValue(Map<String, Object> payload, String key) {
    return Boolean.TRUE.equals(payload.get(key));
  }
}
