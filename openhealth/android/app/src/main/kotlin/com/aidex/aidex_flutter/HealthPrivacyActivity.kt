package com.aidex.aidex_flutter

import android.app.Activity
import android.content.res.Configuration
import android.os.Bundle
import android.widget.ScrollView
import android.widget.TextView
import java.util.Locale

/** Health Connect can open this page without starting Flutter or a sensor session. */
class HealthPrivacyActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val language = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
            .getString("flutter.openHealth.appLanguage", null)
        val localized = when (language) {
            "zh-Hans" -> Locale.SIMPLIFIED_CHINESE
            "en" -> Locale.ENGLISH
            else -> resources.configuration.locales[0]
        }
        val config = Configuration(resources.configuration).apply { setLocale(localized) }
        val strings = createConfigurationContext(config)
        title = strings.getString(R.string.health_privacy_title)
        actionBar?.setDisplayHomeAsUpEnabled(true)
        val inset = (24 * resources.displayMetrics.density).toInt()
        setContentView(ScrollView(this).apply {
            addView(TextView(this@HealthPrivacyActivity).apply {
                setPadding(inset, inset, inset, inset)
                textSize = 17f
                setLineSpacing(0f, 1.2f)
                text = strings.getString(R.string.health_privacy_body)
            })
        })
    }

    override fun onNavigateUp(): Boolean {
        finish()
        return true
    }
}
