// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get eraseLocal => '删除本机数据';

  @override
  String get eraseRetention => '数据会一直保留在此设备上，直到你将其删除。';

  @override
  String get eraseScope =>
      '永久删除此设备上的所有传感器历史记录、日志条目、AI 摘要、密钥和设置。传感器仍保持配对。健康应用、导出文件、备份和其他设备中的副本会保留。';

  @override
  String get eraseAndroid => 'Android 将关闭应用并重置其权限。';

  @override
  String get eraseApple => '完全退出并重新打开应用时将执行删除。';

  @override
  String get eraseConsent => '我知道此操作无法撤销。';

  @override
  String get eraseConfirm => '删除所有本机数据';

  @override
  String get eraseFailed => '无法开始删除。请先完成传感器转移或健康数据导出，然后重试。';

  @override
  String get eraseRestart => '已请求删除。请完全退出 OpenGlucose 并重新打开以完成删除。';

  @override
  String get eraseIncomplete => '删除未完成。请解锁此设备并重试。';

  @override
  String get healthSleepGaps => '间隔';

  @override
  String get journalDuration => '时长';

  @override
  String get peakMore => '更多';

  @override
  String get peakLess => '收起选项';

  @override
  String get peakMatchTime => '请选择更接近此次上升的时间。';

  @override
  String get apkCheck => '检查更新';

  @override
  String apkOffer(int mb) {
    return '从 GitHub 下载更新（$mb MB）？';
  }

  @override
  String get apkAllow => '请在 Android 设置中允许 OpenGlucose 安装应用。';

  @override
  String get apkCurrent => 'OpenGlucose 已是最新版本。';

  @override
  String get apkDenied => '未允许 OpenGlucose 安装应用。点按“更新”以允许。';

  @override
  String get apkCheckFailed => '无法在 GitHub 上检查更新。';

  @override
  String get apkFailed => '未能完成更新。当前应用未更改。';

  @override
  String apkDownloading(int percent) {
    return '正在下载 · $percent%';
  }

  @override
  String get apkVerifying => '正在验证更新…';

  @override
  String get apkAutomatic => '每天检查 GitHub';

  @override
  String get apkUpdate => '更新';

  @override
  String get apkLater => '稍后';

  @override
  String get sensorEnterSerial => '输入序列号';

  @override
  String get sensorSerialHint => '10 位字母或数字';

  @override
  String get sensorPickLabel => '选择照片';

  @override
  String get sensorPhotoFailed => '请选择只含一个包装码的照片，或输入序列号。';

  @override
  String get sensorKnown => '曾连接过';

  @override
  String get sensorLocalPair => '已与本机配对';

  @override
  String get sensorLocalConnection => '已连接到本设备';

  @override
  String get sensorUnavailableNow => '暂时无法连接';

  @override
  String get sensorUnknownSerial => '序列号暂不可用';

  @override
  String get sensorMatchOptions => '请输入完整序列号或选择标签照片。';

  @override
  String get sensorShowSerial => '显示序列号';

  @override
  String get sensorHideSerial => '隐藏序列号';

  @override
  String get experimentsTitle => '实验';

  @override
  String get experimentsGuided => '引导式实验';

  @override
  String get experimentsPreferenceHint => '比较不同的餐食，或尝试午餐后散步。请在“趋势”中开始。';

  @override
  String get experimentsDisableHint => '关闭后，将暂停引导并取消提醒。日志记录会保留。';

  @override
  String get experimentsPreferenceError => '无法保存此选择。请重试。';

  @override
  String get appTitle => 'OpenGlucose';

  @override
  String get settings => '设置';

  @override
  String get cancel => '取消';

  @override
  String get save => '保存';

  @override
  String get saveSettings => '保存设置';

  @override
  String get close => '关闭';

  @override
  String get back => '返回';

  @override
  String get done => '完成';

  @override
  String get continueLabel => '继续';

  @override
  String get skip => '跳过';

  @override
  String get connect => '连接';

  @override
  String get disconnect => '断开连接';

  @override
  String get disconnectSummary => '停止接收实时读数，保留蓝牙配对。';

  @override
  String get disconnectSensorQuestion => '断开此传感器的连接？';

  @override
  String get disconnectSensorDescription =>
      'OpenGlucose 将停止接收读数，也不会自动重新连接。此设备会保留蓝牙配对和已保存的读数。';

  @override
  String get sensorMoveGuide => '更换设备';

  @override
  String get sensorMoveBusy => '正在检查传感器，请将其放在附近。';

  @override
  String get moveSensorSummary => '解除配对并断开连接，以便在另一台设备上设置传感器。';

  @override
  String get moveDeviceUnsupported =>
      'OpenGlucose 无法在此设备上解除配对。断开连接后，传感器仍会保持配对。';

  @override
  String get sensorSessionChanged => '连接已更改。请检查当前传感器后重试。';

  @override
  String get moveHistoryLocal => '已保存的读数会保留在此设备上。新设备会同步传感器中仍保存的读数。';

  @override
  String get removeAllSensorPairings => '移除所有配对';

  @override
  String get unpairAppleCleanup => '如果此设备的蓝牙设置中仍显示传感器已配对，请选择“忽略此设备”。';

  @override
  String get unpairAppleDescription =>
      '传感器只会解除与此设备的配对并断开连接，当前监测会继续。请将传感器放在附近。如出现错误，请勿重试。';

  @override
  String get unpairAccepted => '传感器已断开连接';

  @override
  String get unpairCleanupLater => '稍后';

  @override
  String get moveDestination => '在新设备上打开 OpenGlucose，选择“查找我的传感器”。';

  @override
  String get moveMatchSensor => '核对包装上的传感器信息，然后选择“连接”。';

  @override
  String get tryAgain => '重试';

  @override
  String get scanAgain => '重新扫描';

  @override
  String get findMySensor => '查找我的传感器';

  @override
  String get scanning => '正在扫描…';

  @override
  String get signalWeak => '蓝牙信号弱';

  @override
  String get signalFair => '蓝牙信号一般';

  @override
  String get signalGood => '蓝牙信号良好';

  @override
  String get signalStrong => '蓝牙信号强';

  @override
  String get signalUnknown => '蓝牙信号不可用';

  @override
  String get scanReadyHint => '请将传感器放在附近并打开蓝牙。';

  @override
  String get scanMatchHint => '请核对传感器或包装标签上序列号的最后四位。';

  @override
  String get scanOtherDevices => '其他设备';

  @override
  String get nearbySensors => '附近的传感器';

  @override
  String sensorsFound(int count) {
    return '找到 $count 个';
  }

  @override
  String get noSensorsFound => '尚未找到传感器。请靠近传感器后重试。';

  @override
  String get exploreSampleData => '查看示例数据';

  @override
  String get sampleDataNotSensor => '示例数据——并非来自传感器';

  @override
  String get sensor => '传感器';

  @override
  String get sensors => '传感器';

  @override
  String get currentSensor => '当前传感器';

  @override
  String get connectSensor => '连接传感器';

  @override
  String get sensorCompatibility => '传感器兼容性';

  @override
  String get sensorRevisionUnsupported =>
      'OpenGlucose 无法验证此传感器版本。请先查看“传感器兼容性”，再重新连接。';

  @override
  String get sensorGuideSearch => '按品牌或型号搜索';

  @override
  String get sensorGuideEmpty => '本指南中未找到匹配项。请尝试搜索包装盒上的品牌名称。';

  @override
  String get sensorGuideLive => '读数和历史记录';

  @override
  String get sensorGuideLiveDetails => '一次只能连接一个传感器。以往的使用记录会保留在传感器归档中。';

  @override
  String get sensorGuideCheck => '仅检查蓝牙服务';

  @override
  String get sensorGuideCheckDetails => '经你同意后，应用会检查蓝牙服务，然后断开连接。不会读取血糖值或历史记录。';

  @override
  String get sensorGuideDiscovery => '仅可发现';

  @override
  String get sensorGuideDiscoveryDetails =>
      '扫描可提示可能的传感器系列，但无法识别具体代数、连接传感器或读取血糖值。';

  @override
  String get sensorGuidePlatforms => '设备要求';

  @override
  String get sensorGuideRequirements =>
      '支持 Android 8 及以上版本、iOS 或 iPadOS 14 及以上版本，或搭载 Apple 芯片的 Mac。建议使用 macOS 13 或更高版本。尚未验证与 macOS 11 和 12 的兼容性。';

  @override
  String get sensorGuideVariants => '支持情况因型号、地区和固件而异。扫描发现传感器并不代表兼容。';

  @override
  String get sensorGuideSample => '此演示使用示例数据，无法连接实体传感器。';

  @override
  String get sensorArchive => '传感器归档';

  @override
  String get glucoseAndDisplay => '葡萄糖与显示';

  @override
  String get appleHealth => 'Apple 健康';

  @override
  String get privacyAndData => '隐私与数据';

  @override
  String get privacyPolicy => '隐私政策';

  @override
  String get contactSupport => '联系支持';

  @override
  String get supportPrivacyHint => '请在 GitHub 上反馈问题。内容公开，请勿附上健康数据或设备信息。';

  @override
  String get aboutOpenGlucose => '关于 OpenGlucose';

  @override
  String get advanced => '高级设置';

  @override
  String get language => '语言';

  @override
  String get appLanguage => '应用语言';

  @override
  String get languageSystem => '跟随设备语言';

  @override
  String get languageSystemDescription => '使用设备语言列表中第一种受支持的语言。默认使用英语。';

  @override
  String get languageSpanish => '西班牙语';

  @override
  String get languageGerman => '德语';

  @override
  String get languageFrench => '法语';

  @override
  String get languageEnglish => '英语';

  @override
  String get languageSimplifiedChinese => '简体中文';

  @override
  String get languageSimplifiedChineseNative => '简体中文';

  @override
  String languageCurrent(String language) {
    return '当前：$language';
  }

  @override
  String get languageChangeDescription => '选择 OpenGlucose 使用的语言。此设置不会更改传感器数据。';

  @override
  String get sensorStatusSubtitle => '状态、使用周期、身份和连接';

  @override
  String get noSensorActive => '当前没有活动传感器';

  @override
  String get sensorArchiveSubtitle => '以往传感器会话和导出';

  @override
  String get displaySubtitle => '单位、参考范围和图表样式';

  @override
  String get appleHealthSubtitle => '睡眠、饮食、体能训练与葡萄糖导出';

  @override
  String get privacySubtitle => '本地存储和保留';

  @override
  String get aboutSubtitle => '版本、用途和开源项目';

  @override
  String get advancedSubtitle => '诊断和开发者工具';

  @override
  String get history => '历史读数';

  @override
  String get noPostWarmupHistory => '暂无预热结束后的读数。';

  @override
  String get syncingSensorHistory => '正在同步传感器历史记录…';

  @override
  String get patterns => '趋势';

  @override
  String get weeklyRecap => '每周回顾';

  @override
  String get viewWeeklyRecap => '查看每周回顾';

  @override
  String latestReadingAt(String time) {
    return '最新读数时间：$time';
  }

  @override
  String get connectionDiagnostics => '连接诊断';

  @override
  String get diagnosticScan => '搜索传感器';

  @override
  String get diagnosticConnect => '蓝牙连接';

  @override
  String get diagnosticPair => '配对';

  @override
  String get diagnosticServices => '检查蓝牙服务';

  @override
  String get diagnosticUpdates => '设置实时更新';

  @override
  String get diagnosticVerify => '识别传感器';

  @override
  String get diagnosticSetup => '设置传感器';

  @override
  String get diagnosticHistory => '同步历史记录';

  @override
  String get diagnosticPairIncomplete => '配对未完成';

  @override
  String get diagnosticTimeout => '操作超时';

  @override
  String get diagnosticInUse => '传感器可能正在使用中';

  @override
  String get diagnosticIncomplete => '无法完成这一步';

  @override
  String get diagnosticWorking => '正在进行';

  @override
  String get diagnosticAllow =>
      '在系统设置中允许 OpenGlucose 使用蓝牙。使用安卓设备时，还请检查附近设备或位置信息权限。';

  @override
  String get diagnosticEnable => '在系统设置中确认蓝牙已开启。让传感器靠近设备后重试。';

  @override
  String get diagnosticPairHelp => '让传感器靠近设备，检查是否有其他设备已连接。只接受自己传感器的配对请求。';

  @override
  String get diagnosticWait => '保持 OpenGlucose 打开，让传感器靠近设备，直到此步骤完成。';

  @override
  String get diagnosticRetry =>
      '让传感器靠近设备，检查是否有其他设备已连接。如果问题仍然存在，请复制摘要以便联系技术支持。请勿重置正在使用的传感器。';

  @override
  String get diagnosticPreview => '技术支持摘要';

  @override
  String get diagnosticPrivacy => '仅将上方摘要复制到剪贴板，不含读数或设备标识。不会自动发送任何内容。';

  @override
  String get diagnosticCopy => '复制摘要';

  @override
  String get diagnosticCopied => '已复制摘要';

  @override
  String get diagnosticCopyFailed => '无法复制摘要。请检查剪贴板权限后重试。';

  @override
  String get supportCodeCopied => '已复制支持代码';

  @override
  String get copySupportCode => '复制支持代码';

  @override
  String get chooseAnotherSensor => '选择其他传感器';

  @override
  String get reviewMove => '检查配对解除状态';

  @override
  String get moveNeedsSupport => '解除配对需要技术支持';

  @override
  String get moveSensorToAnotherPhone => '解除传感器配对';

  @override
  String get sensorDetails => '传感器详情';

  @override
  String get sensorAmbiguous => '无法唯一识别此传感器。请远离其他传感器后重新扫描。';

  @override
  String get sensorScanExpired => '扫描结果已过期，请重新扫描。';

  @override
  String get serial => '序列号';

  @override
  String get model => '型号';

  @override
  String get firmware => '固件';

  @override
  String get sensorSoftware => '软件';

  @override
  String get sensorHardware => '硬件';

  @override
  String get sensorRegion => '传感器地区';

  @override
  String get sensorStart => '传感器开始时间';

  @override
  String readingCount(int count) {
    return '$count 条读数';
  }

  @override
  String get showGlucoseInLiveNotification => '在实时通知中显示葡萄糖';

  @override
  String get showGlucoseInLiveNotificationDescription =>
      '允许在 Android 实时通知或 iOS 实时活动中显示葡萄糖读数、趋势和更新时间。任何能查看你锁定屏幕的人都可能看到这些健康数据。';

  @override
  String get showSampleDashboard => '打开示例仪表板';

  @override
  String get sampleDashboard => '示例仪表板';

  @override
  String get openSampleWeeklyRecap => '打开示例每周回顾';

  @override
  String get welcomeTitle => '欢迎使用 OpenGlucose';

  @override
  String get welcomeBody => '一款开源、本地优先的葡萄糖查看工具。专为健康管理、运动和自我探索而设计，不是医疗器械。';

  @override
  String get storedLocallyTitle => '默认存储在本机';

  @override
  String get storedLocallyBody => '历史记录存储在此设备上。你可以选择是否导出数据，或启用集成和 AI 功能。';

  @override
  String get openSourceTitle => '开源且可扩展';

  @override
  String get openSourceBody => '采用 MIT 许可证。你可以查看、扩展并按自己的方式使用。';

  @override
  String get wellnessDisclaimer =>
      'OpenGlucose 仅供健康管理参考。请通过制造商的应用核实读数，做医疗决定前请咨询医生。切勿将本应用用于用药剂量、治疗或紧急情况。';

  @override
  String get howItWorksTitle => '工作方式';

  @override
  String get howItWorksBody => '通过蓝牙连接受支持的传感器。OpenGlucose 会在收到读数时显示。';

  @override
  String get applySensorTitle => '佩戴传感器';

  @override
  String get applySensorBody => '请按照传感器随附的说明进行操作。';

  @override
  String get warmupTitle => '传感器预热';

  @override
  String get warmupBody => '部分传感器在首次读数前需要预热。';

  @override
  String get readingEveryMinuteTitle => '实时读数';

  @override
  String get readingEveryMinuteBody => '读数的更新频率取决于传感器。';

  @override
  String get targetRangeTitle => '设置参考范围';

  @override
  String get targetRangeBody => '图表和趋势使用此范围。你随时可以在设置中更改。';

  @override
  String get targetRangeHint => '默认显示范围为 70–120 mg/dL（3.9–6.7 mmol/L）。';

  @override
  String get readyTitle => '已准备就绪';

  @override
  String get readyBody => '请将传感器放在附近，在蓝牙扫描结果中选择受支持的传感器旁的“连接”。';

  @override
  String get turnOnBluetoothTitle => '打开蓝牙';

  @override
  String get turnOnBluetoothBody => '配对期间请将手机靠近传感器。';

  @override
  String get watchItComeAliveTitle => '查看实时数据';

  @override
  String get watchItComeAliveBody => '图表会在收到新读数时更新。';

  @override
  String get connectMySensor => '连接我的传感器';

  @override
  String get lifeRemainingUnavailable => '无法获取剩余使用时间';

  @override
  String get sensorExpired => '传感器已到期';

  @override
  String hoursLeft(int count) {
    return '还剩 $count 小时';
  }

  @override
  String daysLeft(int count) {
    return '还剩 $count 天';
  }

  @override
  String get minutesShort => '分钟';

  @override
  String get waitingForFirstReading => '正在等待首次读数';

  @override
  String get warmingUp => '预热中';

  @override
  String get warmupComplete => '预热完成';

  @override
  String get warmup => '预热';

  @override
  String get waiting => '等待中';

  @override
  String get notSyncedYet => '尚未同步';

  @override
  String get syncedJustNow => '刚刚同步';

  @override
  String syncedMinutesAgo(int count) {
    return '$count 分钟前已同步';
  }

  @override
  String syncedHoursAgo(int count) {
    return '$count 小时前已同步';
  }

  @override
  String syncedDaysAgo(int count) {
    return '$count 天前已同步';
  }

  @override
  String get stageError => '出错';

  @override
  String get stageDisconnected => '已断开连接';

  @override
  String get stageReconnecting => '正在重新连接';

  @override
  String get stageSettingUp => '正在设置';

  @override
  String get stageConnected => '已连接';

  @override
  String get stageConnecting => '正在连接';

  @override
  String get stageLive => '实时';

  @override
  String get attentionNeeded => '需要注意';

  @override
  String updatedAt(String time) {
    return '更新于 $time';
  }

  @override
  String get openAppToViewGlucose => '打开应用查看你的葡萄糖读数';

  @override
  String get sensorFirstDayHint => '首日 · 读数可能波动';

  @override
  String get sensorWarmingUp => '传感器预热中';

  @override
  String get waitingForSensor => '正在等待传感器';

  @override
  String get waitingForGlucoseUpdate => '正在等待葡萄糖更新';

  @override
  String get unverifiedSensorReading => '无法验证最新读数。将自动重试。';

  @override
  String get sensorReportedFault => '传感器报告故障';

  @override
  String get stale => '数据已过时';

  @override
  String get glucoseUnavailable => '暂无葡萄糖读数';

  @override
  String get warmupWaitingUnit => '正在等待首次读数';

  @override
  String get scanFailed => '无法完成传感器扫描。请检查蓝牙后重试。';

  @override
  String get sensorConnectionFailed => '无法连接传感器。请检查蓝牙，将手机靠近传感器后重试。';

  @override
  String get sensorRefreshFailed => '无法刷新传感器数据。请将手机靠近传感器后重试。';

  @override
  String get sensorSyncFailed => '无法更新传感器数据。请将手机靠近传感器后重试。';

  @override
  String get sensorHistoryRefreshFailed => '无法更新传感器历史记录。请将手机靠近传感器后重试。';

  @override
  String get sensorDetailsFailed => '无法加载传感器详情。请重试。';

  @override
  String get sensorMoveCheckFailed => '无法确认是否可以解除传感器配对。请检查蓝牙设置后再试。';

  @override
  String get sensorMoveStopped => '解除配对已停止。请勿重试。请在设置中检查传感器状态。';

  @override
  String get sessionCleanupFailed => '传感器已断开连接，但应用未能完成本地清理。请检查设置后再试。';

  @override
  String get localHistoryFailed => '无法更新本地传感器历史记录。请重试。';

  @override
  String get clearSelectionFailed => '无法安全清除所选传感器。请重试。';

  @override
  String get clearSensorMoveFailed => '无法清除解除配对的状态。请检查设置后再继续。';

  @override
  String get lockPrivacyFailed => '无法更新锁定屏幕隐私设置。敏感数值仍会保持隐藏。';

  @override
  String get lockDisplayFailed => '无法更新锁定屏幕显示。敏感数值仍会保持隐藏。';

  @override
  String get saveSelectionFailed => '无法将此传感器保存在手机上。请保持应用打开后重试。';

  @override
  String get saveSensorHistoryFailed => '无法将最新传感器数据保存在手机上。应用将稍后重试。';

  @override
  String get clearLockStateFailed => '无法清除锁定屏幕上的私密状态。请在设置中重试。';

  @override
  String get appActionFailed => '应用无法完成此操作。请重试。';

  @override
  String get moveAndroidOnly => 'OpenGlucose 无法在此设备上解除传感器配对。';

  @override
  String get moveConnectFirst => '请先连接传感器，再解除配对。';

  @override
  String get moveUnauthenticated => '传感器连接尚未完成身份验证。';

  @override
  String get moveNoLocalBond => '传感器当前并未与此设备配对。';

  @override
  String get moveBondUnconfirmed => 'Android 无法确认传感器的蓝牙绑定。';

  @override
  String get moveUnsupported => '此传感器不支持通过 OpenGlucose 解除配对。';

  @override
  String get moveCodeRequired => '该传感器需要应用当前没有的授权码。';

  @override
  String get moveFeatureChanged => '传感器的解除配对选项已更改。请重新打开设置并检查这些选项。';

  @override
  String get moveSaveFailed => '应用无法保存解除配对的状态。请勿重试。';

  @override
  String get moveRejected => '传感器未接受解除配对请求。';

  @override
  String get moveDisconnectUnconfirmed => '传感器已接受请求，但未确认已断开连接。请勿重试。';

  @override
  String get moveOldBondRemains =>
      '传感器已接受请求，但 Android 仍保留旧的绑定。请在 Android 蓝牙设置中忽略此传感器。请勿重试。';

  @override
  String get interruptedMoveUnknown =>
      '无法确认传感器是否已响应。请勿重新连接、在蓝牙设置中忽略此传感器、断开连接或重试。请联系技术支持。';

  @override
  String get interruptedMoveAccepted =>
      '传感器已接受解除配对请求。请勿重试。请检查蓝牙设置，然后在 OpenGlucose 中完成解除配对。';

  @override
  String get interruptedMoveReview => '请在蓝牙设置中检查配对状态。请勿重试。';

  @override
  String timeframeMinutesShort(int minutes) {
    return '$minutes分钟';
  }

  @override
  String get bluetoothPermissionRequired =>
      'OpenGlucose 需要蓝牙访问权限。请在手机设置中允许蓝牙及应用请求的附近设备权限。部分手机还需要允许并开启定位服务才能扫描。然后重试。';

  @override
  String get bluetoothOff => '蓝牙已关闭。请在手机快捷设置或设置中打开蓝牙，然后重新扫描。';

  @override
  String get bluetoothUnavailable => '此手机当前无法使用蓝牙。请重启蓝牙或手机后再试。';

  @override
  String get pairingRejected =>
      '手机未完成配对。请将手机靠近传感器，并接受系统配对提示。若此传感器已与另一部手机绑定或连接，请先停止另一部手机上的连接，再重试。请勿重置正在使用的传感器。';

  @override
  String get pairingTimedOut =>
      '配对超时。请将手机靠近传感器，并接受系统配对提示。如果另一部手机正在使用此传感器，请先停止该连接后再试。';

  @override
  String get sensorPossiblyInUse =>
      '传感器在设置过程中变得不可用。它可能超出范围，或已与另一部手机绑定或连接。请将手机靠近传感器，如有需要请停止另一部手机上的连接后再试。请勿重置正在使用的传感器。';

  @override
  String get sensorDisconnected => '传感器已断开连接。请将此设备移到传感器的蓝牙范围内。';

  @override
  String get bluetoothSetupTimedOut => '蓝牙连接超时。请将此设备移到传感器的蓝牙范围内。';

  @override
  String get bluetoothSetupFailed => '无法完成蓝牙设置。请重启蓝牙后再试。';

  @override
  String get appPurpose =>
      'OpenGlucose 是健康管理/参考软件，不是医疗器械。请勿将其用于诊断、用药或胰岛素剂量、治疗决策或紧急监测。';

  @override
  String get unit => '单位';

  @override
  String get chartStyle => '图表样式';

  @override
  String get chartLineHint => '折线在当前和归档图表中连接读数，在趋势图中连接中位数。';

  @override
  String get chartDotsHint => '圆点在当前和归档图表中表示读数，在趋势图中表示中位数。选择较短的时段可查看更多细节。';

  @override
  String get chartCandlesHint =>
      '在当前和归档图表中，空心表示上升，实心表示下降，上下影线表示最高值和最低值。趋势图显示中位数和分布范围。';

  @override
  String get targetLow => '目标下限 (mg/dL)';

  @override
  String get targetHigh => '目标上限 (mg/dL)';

  @override
  String get targetRangeInvalid => '请输入两个正数，上限必须高于下限。';

  @override
  String get line => '折线';

  @override
  String get dots => '点';

  @override
  String get candles => '蜡烛图';

  @override
  String get preferencesSection => '偏好设置';

  @override
  String get dataAndIntegrationsSection => '数据与集成';

  @override
  String get appSection => '应用';

  @override
  String archivedSensorsCount(int count) {
    return '$count 个以往传感器';
  }

  @override
  String get aiAndModels => 'AI 与模型';

  @override
  String get noActiveSensor => '没有活动传感器';

  @override
  String get previousDataStaysOnThisPhone => '你以往的数据会保留在此手机上。';

  @override
  String get inactiveSensorExpired =>
      '你的上一枚传感器已到期。此前的读数仍保留在这里——连接新的传感器以继续查看实时葡萄糖。';

  @override
  String get inactiveSensorReplaced =>
      '你的上一枚传感器已更换。此前的读数仍保留在这里——连接新的传感器以继续查看实时葡萄糖。';

  @override
  String get inactiveSensorDisconnected =>
      '当前没有活动传感器。此前的读数仍保留在这里——连接传感器以继续查看实时葡萄糖。';

  @override
  String get inactiveSensorWelcome => '由你掌握自己的葡萄糖数据。连接传感器以查看实时读数和趋势。';

  @override
  String get bluetoothOffTitle => '蓝牙已关闭';

  @override
  String get bluetoothPermissionTitle => '需要蓝牙访问权限';

  @override
  String get bluetoothUnavailableTitle => '蓝牙不可用';

  @override
  String get scanSensorsFailedTitle => '无法扫描传感器';

  @override
  String get scanSensorHelp => '请检查蓝牙，将传感器保持在附近，然后重试。';

  @override
  String get scanSensorHelpShort => '请检查蓝牙后重新扫描。';

  @override
  String get yourGlucoseHistory => '你的葡萄糖历史读数';

  @override
  String get firstReading => '首条读数';

  @override
  String get latestReading => '最新读数';

  @override
  String get storedSessions => '已存储会话';

  @override
  String get historySessionSeparation =>
      '每枚传感器都会在“传感器归档”中保留自己的图表，因此不同会话不会连接成一条线。';

  @override
  String get demoDataWarning => '示例数据——并非真实葡萄糖读数';

  @override
  String lastAt(String time) {
    return '最新时间：$time';
  }

  @override
  String get failedToStart => 'OpenGlucose 无法启动。请稍后重试。';

  @override
  String get sensorHistoryRecovery =>
      '为保护已保存的传感器历史记录，OpenGlucose 已停止启动。请勿卸载应用或清除数据。请重试。如果仍显示此消息，请联系支持团队，无需分享读数。';

  @override
  String counter(int count) {
    return '计数器 $count';
  }

  @override
  String get demoTransport => '示例传输';

  @override
  String get reviewInterruptedSensorMove => '完成解除配对';

  @override
  String get interruptedSensorMoveReview =>
      '请在蓝牙设置中等待传感器断开连接。如果仍显示已配对，请在此处忽略该传感器。确认已解除配对后再继续。OpenGlucose 会清除提示，不会联系传感器。';

  @override
  String get interruptedSelectedSensorMoveReview =>
      '请在蓝牙设置中等待传感器断开连接。如果仍显示已配对，请在此处忽略该传感器。确认已解除配对后再继续。OpenGlucose 会归档本次监测记录并清除提示，不会联系传感器。';

  @override
  String get checkedBluetooth => '我已检查蓝牙';

  @override
  String get interruptedSensorMoveCouldNotClear => '无法在 OpenGlucose 中完成解除配对。';

  @override
  String get sensorNoLongerActive => '此传感器不再处于活动状态';

  @override
  String get inactiveSensorSettingsDescription => '请返回“设置”查看“传感器归档”，或连接另一枚传感器。';

  @override
  String get backToSettings => '返回设置';

  @override
  String get sensorArchiveEmpty => '传感器到期或更换后，会在此处显示以往的传感器。';

  @override
  String get previousSensor => '以往传感器';

  @override
  String archiveSessionSummary(String reason, String readings, String date) {
    return '$reason · $readings$date';
  }

  @override
  String archiveHistoryOnly(String reason) {
    return '$reason · 仅保留历史读数，未连接';
  }

  @override
  String get readings => '读数';

  @override
  String get started => '开始时间';

  @override
  String get ended => '结束时间';

  @override
  String get recapThisSensor => '查看此传感器的回顾';

  @override
  String get exportData => '导出数据';

  @override
  String get exportRawReadings => '导出原始读数';

  @override
  String get exportCurrentSensorData => '当前传感器读数';

  @override
  String get currentSensorExportPreview => '原始数值，未应用显示校正或平滑处理。';

  @override
  String get exportArchivedSensorData => '已归档读数';

  @override
  String storedGlucoseReadings(int count) {
    return '$count 条葡萄糖读数';
  }

  @override
  String hiddenWarmupDisclosure(int count) {
    return '其中 $count 条来自预热期';
  }

  @override
  String get dateRangeUnavailable => '日期范围不可用';

  @override
  String get includedInFile => '文件详情';

  @override
  String get exportIncludesGlucose => '• 以 mg/dL 和 mmol/L 表示的葡萄糖数值';

  @override
  String get exportIncludesTiming => '• 读数时间、来源和传感器分钟数';

  @override
  String get exportIncludesQuality => '• 原始质量字段和暂定状态';

  @override
  String get exportIncludesArchive => '• 归档原因和会话时间';

  @override
  String get exportIncludesSession => '• 会话开始时间和最近一次读数的时间';

  @override
  String get exportIncludeActivities => '在 CSV 中包含活动';

  @override
  String get reviewRecentRises => '查看近期血糖上升';

  @override
  String get exportPersonalActivities => '在我的 CSV 中包含 Apple 健康和日志中的活动';

  @override
  String get exportPersonalCsvDetails =>
      '仅含时间、类型和营养数据。若要在本机保存副本，请在“文件”中选择“我的 iPhone”或“我的 iPad”。';

  @override
  String get exportSaveCsvToFiles => '将 CSV 存储到“文件”';

  @override
  String get exportSavingCsv => '正在存储 CSV…';

  @override
  String get exportActivityDetails => '包含日志和健康应用中的时间、类型和营养数据。不含姓名或备注内容。';

  @override
  String get exportActivitiesChanged => '活动已更改。请重新检查导出内容。';

  @override
  String get exportExcludesIdentity => '不含传感器或设备 ID';

  @override
  String shareFormat(String format) {
    return '分享 $format';
  }

  @override
  String get archivedSensorExportPreparing => '正在准备导出…';

  @override
  String get archivedSensorExportSharing => '正在分享导出文件…';

  @override
  String get archivedSensorExportFinishing => '正在完成导出…';

  @override
  String get sensorExportFailed => '导出失败。';

  @override
  String get archiveReasonExpired => '已到期';

  @override
  String get archiveReasonReplaced => '已更换';

  @override
  String get archiveReasonDisconnected => '已断开连接';

  @override
  String get storedInMacAppContainer => '存储在此 Mac 的应用容器中';

  @override
  String get storedOnDevice => '存储在此设备上';

  @override
  String get localDataMacDescription =>
      '应用将传感器身份和葡萄糖历史记录存储在此 Mac 上。此预览版尚未验证备份排除设置。请检查此 Mac 的备份设置。';

  @override
  String get localDataDeviceDescription =>
      '应用将传感器身份和葡萄糖历史记录存储在本机，并将这些记录排除在设备备份之外。';

  @override
  String get noOpenGlucoseCloud => '没有 OpenGlucose 云端服务';

  @override
  String get noOpenGlucoseCloudDescription =>
      '你可以自行选择启用哪些集成和导出哪些文件。每次导出 CSV 时，只有勾选相应选项才会包含活动。';

  @override
  String appVersion(String version) {
    return '版本 $version';
  }

  @override
  String get aboutAppDescription =>
      '一款开源、本地优先的健康管理应用，用于查看你自己的葡萄糖数据。OpenGlucose 不是医疗器械，也不提供诊断或治疗建议。';

  @override
  String get referenceRange => '参考范围';

  @override
  String get referenceLow => '下限';

  @override
  String get referenceHigh => '上限';

  @override
  String get referenceReset => '使用默认值';

  @override
  String get displaySaveError => '无法保存显示设置。请重试。';

  @override
  String get sampleDisplayNote => '对单位、范围和图表样式的更改仅适用于本次示例。';

  @override
  String get displaySettings => '显示设置';

  @override
  String get targetLowMgdl => '目标下限 (mg/dL)';

  @override
  String get targetHighMgdl => '目标上限 (mg/dL)';

  @override
  String get reviewSelectedInterruptedMove => '检查配对解除状态';

  @override
  String get removeAllSensorPhoneBonds => '移除传感器上的所有配对？';

  @override
  String get moveSensorToAnotherPhoneQuestion => '要解除传感器配对吗？';

  @override
  String get removeAllSensorPhoneBondsDescription =>
      '此传感器只能一次解除所有低功耗蓝牙配对。它会解除与此设备和其他所有已配对设备的配对，然后断开连接。当前监测会继续。请将传感器放在附近。如出现错误，请勿重试。';

  @override
  String get moveSensorToAnotherPhoneDescription =>
      '此操作会移除传感器和此 Android 设备上的配对并断开连接，当前监测会继续。请将传感器放在附近。如出现错误，请勿重试。';

  @override
  String get moveSensor => '解除传感器配对';

  @override
  String get sensorReadyToPairAnotherPhone => '可以在新设备上配对了';

  @override
  String get sensorCannotMoveSafely => 'OpenGlucose 无法安全地解除此传感器的配对。';

  @override
  String get sensorTransferStopped => '解除配对已停止。请勿重试。';

  @override
  String get developer => '开发者';

  @override
  String get mockScenario => '模拟场景';

  @override
  String get simulatedSensorState => '模拟的传感器状态';

  @override
  String get engineeringControls => '工程控制';

  @override
  String get engineeringControlsDescription => '用于诊断和传感器数据排查的高级校正项。';

  @override
  String get calibrationScale => '校准比例';

  @override
  String get calibrationOffset => '校准偏移量';

  @override
  String get cropFirstSamples => '裁剪前 N 个样本';

  @override
  String get engineeringValuesInvalid => '请输入有效的工程校正值。';

  @override
  String get engineeringSettingsSaved => '工程设置已保存。';

  @override
  String get saveEngineeringSettings => '保存工程设置';

  @override
  String get clearActiveSensorCache => '清除活动传感器缓存';

  @override
  String get clearActiveSensorCacheDescription =>
      '只清除活动传感器的本地缓存。不会删除传感器归档，传感器上的可用读数可能会再次下载。';

  @override
  String get metadata => '元数据';

  @override
  String get diagnostics => '诊断信息';

  @override
  String get noDiagnosticsLoaded => '尚未加载诊断信息。';

  @override
  String get calibrations => '校准记录';

  @override
  String get noCalibrationEntries => '尚未加载校准记录。';

  @override
  String get logs => '日志';

  @override
  String get noLogs => '暂无日志。';

  @override
  String get clearActiveSensorCacheQuestion => '清除活动传感器缓存？';

  @override
  String get clearActiveSensorCacheReview =>
      '这只会移除活动传感器的本地缓存历史记录。已归档传感器会保留，可用读数可能会再次下载。';

  @override
  String get clearCache => '清除缓存';

  @override
  String get activeSensorCacheCleared => '活动传感器缓存已清除。';

  @override
  String get noActiveSensorCacheCleared => '没有活动传感器缓存可清除。';

  @override
  String timeframeHoursShort(int hours) {
    return '$hours小时';
  }

  @override
  String timeframeDaysShort(int days) {
    return '$days天';
  }

  @override
  String get timeframeAll => '全部';

  @override
  String chartMinute(int minute) {
    return '第 $minute 分钟';
  }

  @override
  String chartAxisMinute(int minute) {
    return '第$minute分钟';
  }

  @override
  String get patternsDescription => '用于自我探索的观察结果，不是医疗指标。';

  @override
  String get timeInRange => '范围内时间';

  @override
  String get trendsReadingsInRange => '范围内读数占比';

  @override
  String get belowAbove => '低于 / 高于';

  @override
  String get belowAboveRange => '低于 / 高于范围';

  @override
  String get average => '平均值';

  @override
  String get variabilityCv => '波动性（CV）';

  @override
  String get estimatedGmi => '估算 GMI';

  @override
  String get spikes => '高峰次数';

  @override
  String get unavailable => '不可用';

  @override
  String timeInRangeExplanation(String low, String high) {
    return '读数位于 $low 至 $high 之间的比例。';
  }

  @override
  String get belowAboveExplanation => '读数低于下限或高于上限的频率。';

  @override
  String get averageExplanation => '此时间范围内所有读数的平均值。';

  @override
  String variabilityExplanation(String standardDeviation) {
    return '读数围绕平均值的离散程度（标准差 $standardDeviation）。数值较低通常更稳定。';
  }

  @override
  String get estimatedGmiExplanation => '根据 14 天平均葡萄糖得出的粗略指标，不是实验室检测结果。';

  @override
  String spikesExplanation(String high) {
    return '读数超过 $high 的次数。';
  }

  @override
  String patternsInsufficientCoverage(
    String timeframe,
    int readingCount,
    int activeDays,
    int minimumReadings,
    int minimumActiveDays,
  ) {
    return '此 $timeframe 时间范围内的读数还不够。当前有 $readingCount 条读数，覆盖 $activeDays 天；至少需要 $minimumReadings 条读数且覆盖 $minimumActiveDays 天后才会显示趋势。';
  }

  @override
  String get samplePreviewTitle => '查看 OpenGlucose 的工作方式';

  @override
  String get samplePreviewDescription =>
      '此私密预览仅在内存中生成。它不能连接传感器、导出数据、发送通知，也不会与真实葡萄糖历史记录混合。';

  @override
  String get glucoseHistory => '葡萄糖历史读数';

  @override
  String get sampleBadge => '示例';

  @override
  String get sampleWeeklyRecap => '示例每周回顾';

  @override
  String get sensorLifecycle => '传感器使用周期';

  @override
  String get sensorLifecycleUnknownBody => '无法获取传感器的开始时间或预计使用期限。';

  @override
  String get active => '运行中';

  @override
  String get expiringSoon => '即将到期';

  @override
  String get expired => '已到期';

  @override
  String get lifeUsed => '已用';

  @override
  String warmupTimeLeft(int minutes) {
    return '还剩 $minutes 分钟';
  }

  @override
  String get sensorAge => '传感器使用时长';

  @override
  String get timeRemaining => '剩余时间';

  @override
  String get totalLife => '总使用期限';

  @override
  String sensorTotalLife(int days) {
    return '$days 天';
  }

  @override
  String get lastSync => '上次同步';

  @override
  String get notYet => '尚未同步';

  @override
  String get justNow => '刚刚';

  @override
  String minutesAgo(int count) {
    return '$count 分钟前';
  }

  @override
  String hoursAgo(int count) {
    return '$count 小时前';
  }

  @override
  String daysAgo(int count) {
    return '$count 天前';
  }

  @override
  String get sensorWarmupLifecycleBanner => '预热期间，请将设备放在传感器附近。';

  @override
  String sensorExpiringSoonBanner(String remaining) {
    return '此传感器将在 $remaining 后到期。请备好替换传感器，以免错过读数。';
  }

  @override
  String get sensorExpiredDetails => '此传感器会话已结束。之前的读数已保存在历史记录中。';

  @override
  String get lastReadingPreservedBelow => '最后一条读数会保留在下方。';

  @override
  String lastReadingAndHistoryPreserved(String time) {
    return '最后一条读数：$time。你的历史记录已保留。';
  }

  @override
  String get nextSteps => '后续步骤';

  @override
  String get replaceExpiredSensorStep => '取下并妥善处置已到期的传感器。';

  @override
  String get applyReplacementSensorStep => '请按照新传感器随附的说明进行操作。';

  @override
  String get startNewSensorSessionStep => '轻点下方按钮以开始新的传感器会话。';

  @override
  String get replaceSensor => '更换传感器';

  @override
  String get weeklyRecapDescription => '过去 7 天的趋势和观察结果——用于自我探索，不是医疗建议。';

  @override
  String get weeklyOverviewTitle => '本周概览';

  @override
  String weeklyOverviewSubtitle(int activeDays, int readingCount) {
    return '7 天中有 $activeDays 天包含读数 · 共 $readingCount 条读数。';
  }

  @override
  String get belowAboveRangeExplanation => '读数低于你的下限和高于你的上限的比例。';

  @override
  String get weeklyAverageExplanation => '本周每条读数的平均值。';

  @override
  String get lowestHighest => '最低 / 最高';

  @override
  String get observedRangeExplanation => '此 7 天时间范围内观察到的范围。';

  @override
  String get variabilityExplanationNoSd => '读数围绕平均值的离散程度。数值较低通常更稳定。';

  @override
  String get dataCoverage => '数据覆盖情况';

  @override
  String get dataCoverageDescription => '此回顾所依据的数据量。';

  @override
  String get timestampedReadingsExplanation => '此 7 天时间范围内带时间戳的读数。';

  @override
  String get daysRepresented => '涵盖天数';

  @override
  String get daysRepresentedExplanation => '至少包含一条读数的日历日。';

  @override
  String get observedSpan => '观察时段';

  @override
  String get observedSpanExplanation => '第一条和最后一条纳入读数之间的时间。';

  @override
  String durationDays(String value) {
    return '$value 天';
  }

  @override
  String durationHours(int value) {
    return '$value 小时';
  }

  @override
  String daysOfSeven(int activeDays) {
    return '共 7 天中的 $activeDays 天';
  }

  @override
  String get versusLastWeek => '与上周相比';

  @override
  String get weekOverWeekChange => '逐周变化。';

  @override
  String previousWeekComparisonDescription(int readingCount, int activeDays) {
    return '上周有 $readingCount 条读数，覆盖 $activeDays 天。只有两周都有足够的数据覆盖时才会显示比较。';
  }

  @override
  String get versusLastWeekDescription => '本周与此前 7 天的比较。';

  @override
  String get noPriorWeek => '无上周数据';

  @override
  String get aboutTheSame => '大致相同';

  @override
  String percentagePoints(String value) {
    return '$value 个百分点';
  }

  @override
  String get daysByTimeInRange => '按范围内时间排序的日期';

  @override
  String get daysByTimeInRangeDescription => '按处于目标范围内的时间排序。';

  @override
  String get mostInRange => '范围内时间最多';

  @override
  String get leastInRange => '范围内时间最少';

  @override
  String weekdayRangeSummary(String day, int percent, String average) {
    return '$day · 范围内 $percent% · 平均 $average';
  }

  @override
  String get topSpikes => '最大上升波动';

  @override
  String get topSpikesDescription => '本周最大的向上波动。';

  @override
  String noSpikesThisWeek(String high) {
    return '本周没有读数超过 $high。';
  }

  @override
  String spikeRiseExplanation(String amount, String baseline) {
    return '从 $baseline 上升了 $amount。';
  }

  @override
  String get weeklyDailyAveragesTitle => '本周每日平均读数';

  @override
  String get weeklyDailyAveragesDescription => '此 7 天时间范围内每天的平均读数。';

  @override
  String get notEnoughReadingsYet => '读数还不够';

  @override
  String weeklyInsufficientCoverage(
    int readingCount,
    int activeDays,
    int minimumReadings,
    int minimumActiveDays,
  ) {
    return '此 7 天时间范围内当前有 $readingCount 条读数，覆盖 $activeDays 天。至少需要 $minimumReadings 条读数且覆盖 $minimumActiveDays 天后才会显示趋势，因此稀疏的历史记录不会被呈现为可靠趋势。';
  }

  @override
  String get weeklyRecapDisclaimer =>
      '这些是用于自我探索的健康观察。OpenGlucose 不是医疗器械，本回顾不构成诊断或医疗建议。请向合格的专业人士咨询健康决策。';

  @override
  String get aiInsights => 'AI 洞察';

  @override
  String get aiWellnessPrivacyNotice =>
      '云端 AI 默认关闭。连接测试不会发送健康数据。只有确认发送汇总后，才会分享统计数据。仅供健康管理参考。';

  @override
  String get customCloudProvider => '自定义云端服务';

  @override
  String get advancedSendsAggregatesOffDevice => '高级 · 将汇总数据发送到设备外';

  @override
  String get enableCloudAi => '启用云端 AI';

  @override
  String get cloudAiDisabledByDefault => '默认关闭。需要你自己的 API 密钥。';

  @override
  String get apiBaseUrl => '兼容 OpenAI 的基础地址';

  @override
  String get aiModel => '模型';

  @override
  String get authScheme => '认证方式';

  @override
  String get authSchemeBearer => 'Bearer（兼容 OpenAI）';

  @override
  String get authSchemeXApiKey => 'x-api-key';

  @override
  String get apiKeyStoredSecurely => 'API 密钥（安全存储）';

  @override
  String get aiSessionKey => '本次会话的 API 密钥';

  @override
  String get aiSessionKeyHint => '此 Mac 无法将密钥存入钥匙串。每次启动应用时都需重新输入。';

  @override
  String get aiSessionKeyActive => '密钥已存入内存。留空即可继续为此服务使用该密钥。';

  @override
  String get aiSessionWarning =>
      '钥匙串不可用。OpenGlucose 仅将密钥保存在内存中，直到你移除密钥或退出应用。关闭窗口后应用仍会运行。';

  @override
  String get aiSessionConfirm => '在本次会话中使用此密钥？';

  @override
  String get aiSessionAccept => '仅本次使用';

  @override
  String get aiSessionLocal => '保存服务设置不会发送任何数据。';

  @override
  String get aiSessionSaved => '服务设置已保存。密钥仅在退出应用前有效。';

  @override
  String get aiSessionPrivacy =>
      '云端 AI 为可选功能。只有确认发送汇总后，才会分享统计数据。单条读数和备注内容会留在这台 Mac 上。仅供健康管理参考。';

  @override
  String get aiSendTitle => '发送过去 24 小时的汇总数据？';

  @override
  String get aiSendDetails =>
      '此服务将收到用于身份验证的 API 密钥、葡萄糖统计数据、事件次数和记录的碳水化合物总量。数据保留遵循该服务的政策。OpenGlucose 会将结果保存在此设备上。';

  @override
  String get aiSummaryTitle => '24 小时葡萄糖摘要';

  @override
  String get aiSummaryAverage => '平均葡萄糖值';

  @override
  String get aiSummaryRange => '最低值至最高值';

  @override
  String get aiSummarySpread => '标准差';

  @override
  String get aiSummaryDisclaimer =>
      '服务提供方选择了这些统计项目，数值由 OpenGlucose 在本设备上计算。仅供健康参考。';

  @override
  String get aiSendAction => '发送汇总';

  @override
  String get aiProviderChanged => '服务地址或认证方式已更改，请重新输入密钥。';

  @override
  String get aiInvalidProvider =>
      '请输入模型和 HTTPS 地址。地址不能包含凭据、查询参数或片段。密钥只能填在 API 密钥栏中。';

  @override
  String get aiSaveFailed => '无法保存服务设置，请重试。';

  @override
  String get aiStorageFailed => '安全存储不可用。请在设备解锁后重试。';

  @override
  String get aiMissingCoverage => '生成汇总需要过去一天内至少 24 条读数，且跨度至少为 12 小时。未发送任何数据。';

  @override
  String get aiNeedsKey => '请输入 API 密钥，以在本次会话中启用云端 AI。';

  @override
  String get apiKeySavedMask => '••••••••（已保存）';

  @override
  String get pasteApiKey => '粘贴你的密钥';

  @override
  String get apiKeySavedHint => '已保存密钥。留空即可保留它。';

  @override
  String get apiKeyPlainTextHint => '绝不会以明文方式存储。';

  @override
  String get saveProvider => '保存服务设置';

  @override
  String get removeKey => '移除密钥';

  @override
  String get aiGenerateSummary => '生成汇总';

  @override
  String get aiTestConnection => '测试连接';

  @override
  String get aiTestTitle => '保存服务设置并测试连接？';

  @override
  String get aiTestDetails => '服务提供商会收到你的 API 密钥、模型名称和一条要求回复“OK”的请求。不会发送健康数据。';

  @override
  String get aiTestAccept => '保存并测试';

  @override
  String get aiTesting => '正在测试连接…';

  @override
  String get aiTestPassed => '连接已验证。';

  @override
  String get aiTestFailed => '无法验证连接。请检查服务设置。';

  @override
  String get providerSettingsSaved => '已保存服务设置。';

  @override
  String get apiKeyRemoved => '已移除 API 密钥。';

  @override
  String get savingProviderSettings => '正在保存服务设置…';

  @override
  String get enableCloudAiBeforeTesting => '请先启用云端 AI 再测试。';

  @override
  String get addApiKeyBeforeTesting => '请先输入 API 密钥。';

  @override
  String get generatingAiInsight => '正在生成…';

  @override
  String get aiDisabledOrNoKey => 'AI 已关闭或未设置密钥。';

  @override
  String generatedAndSaved(String title) {
    return '已生成并保存：“$title”。';
  }

  @override
  String get couldNotGenerateAiInsight => '无法生成 AI 洞察。';

  @override
  String get integrations => '集成';

  @override
  String get integrationsIntro => '选择要在图表上显示的内容以及要与 Apple 健康共享的数据。';

  @override
  String get healthChartTitle => '在图表上显示';

  @override
  String get healthChartAppleIntro => '从 Apple 健康读取过去 24 小时的数据。展开分组可单独选择各项。';

  @override
  String get healthChartAllowAll => '全部允许';

  @override
  String get healthChartTurnOffAll => '全部关闭';

  @override
  String get healthChartPeriods => '睡眠和体能训练';

  @override
  String get healthChartFoodDrinks => '饮食';

  @override
  String get healthConnect => '健康数据共享';

  @override
  String get healthConnectSubtitle => '睡眠、饮食、体能训练等';

  @override
  String get healthConnectIntro => '在图表中显示活动，或将葡萄糖读数分享至健康数据共享。';

  @override
  String get healthActivities => '活动';

  @override
  String get samsungHealthTitle => '三星健康与 Galaxy Watch';

  @override
  String get samsungHealthSetup =>
      '在三星健康 → 设置 → 健康数据共享中，允许三星健康写入睡眠和运动数据。在此开启“睡眠”和“体能训练”，即可在“当前”图表中查看。';

  @override
  String get samsungHealthSync => '在三星健康中下拉以同步手表，然后在此刷新图表。';

  @override
  String get healthConnectExportTitle => '导出到健康数据共享';

  @override
  String get healthConnectExportDescription =>
      '点按“立即同步”可分享已确认的传感器葡萄糖读数和测量时间。在健康数据共享中授权后，三星健康即可读取这些数据。';

  @override
  String get healthConnectEnableFirst => '请先开启健康数据共享导出，再同步。';

  @override
  String get healthConnectGlucoseDenied => '请在健康数据共享中允许写入葡萄糖读数，然后重试。';

  @override
  String get healthConnectGlucoseFailed => '无法同步葡萄糖读数。请检查健康数据共享，然后重试。';

  @override
  String get wearGlucoseTitle => '在 Wear OS 上显示葡萄糖读数';

  @override
  String get wearGlucoseSetup =>
      '在手表上安装 OpenGlucose，并将其复杂功能添加到表盘。附近所有已配对且使用此复杂功能的手表都能显示你的葡萄糖读数。每条读数最多显示 10 分钟，即使手表已锁定或断开连接。Google Play 服务可能会通过 Google 服务器转发读数。';

  @override
  String get wearGlucoseDisableFailed => '已停止共享。重启后可能会恢复共享。请再次尝试关闭共享。';

  @override
  String get wearGlucoseRetryDisable => '再次尝试关闭共享';

  @override
  String get wearGlucoseUnavailable => '无法连接手表。请检查手表上的应用和连接状态。';

  @override
  String get wearGlucoseWaiting => '正在等待近期读数。';

  @override
  String get wearGlucoseFailed => '无法保存手表设置。';

  @override
  String get wearGlucoseSent => '已发送至手表';

  @override
  String get wearGlucoseRetry => '重新发送';

  @override
  String get healthConnectPermissions =>
      '关闭某个类别会将其从图表中移除。Android 可能会合并相关权限。请在健康数据共享中管理访问权限。';

  @override
  String get healthConnectOpen => '打开健康数据共享';

  @override
  String get healthConnectUnavailable => '健康数据共享不可用。请在支持的设备上检查更新或安装该应用。';

  @override
  String get healthConnectDenied => '请在健康数据共享中允许访问，然后重试。';

  @override
  String get healthConnectReadOnly => '只读。请在健康数据共享中管理此记录。';

  @override
  String get healthConnectSleepDetail =>
      '间隔不超过 30 分钟的睡眠阶段合并为一次睡眠。间隔时间不计入睡眠时长。若没有睡眠阶段数据，则按记录的总时长计算。';

  @override
  String get healthChartDemo => '使用模拟葡萄糖数据时，健康数据不可用。';

  @override
  String get healthChartRecords => '查看记录';

  @override
  String get healthChartFood => '饮食与热量';

  @override
  String get healthChartFoodDetail => '显示已记录的食物名称、热量、碳水化合物、蛋白质、脂肪、糖和膳食纤维。';

  @override
  String get healthChartWater => '饮水量';

  @override
  String get healthChartCaffeine => '咖啡因';

  @override
  String get healthChartActiveEnergy => '活动消耗热量';

  @override
  String get healthChartBasalEnergy => '静息消耗热量';

  @override
  String get healthChartBasalEstimate => '健康数据共享可能会根据基础代谢率估算静息消耗热量。';

  @override
  String get healthChartSteps => '步数';

  @override
  String get healthChartDistance => '距离';

  @override
  String get healthChartWalkingRunning => '步行和跑步距离';

  @override
  String get healthChartExerciseTime => '锻炼时长';

  @override
  String get healthChartFlights => '已爬楼层';

  @override
  String get healthChartHeartRate => '心率';

  @override
  String get healthChartRestingHeartRate => '静息心率';

  @override
  String get healthChartHrv => '心率变异性';

  @override
  String get healthChartRespiratoryRate => '呼吸频率';

  @override
  String get healthChartOxygen => '血氧饱和度';

  @override
  String get healthChartWeight => '体重';

  @override
  String get healthChartBodyFat => '体脂率';

  @override
  String get healthChartMindful => '正念';

  @override
  String get healthChartCalories => '摄入热量';

  @override
  String get healthChartCarbs => '碳水化合物';

  @override
  String get healthChartProtein => '蛋白质';

  @override
  String get healthChartFat => '脂肪';

  @override
  String get healthChartSugar => '糖';

  @override
  String get healthChartFiber => '膳食纤维';

  @override
  String get healthChartDrinks => '饮水和咖啡因';

  @override
  String get healthChartActivity => '运动与能量';

  @override
  String get healthChartBody => '身体指标与正念';

  @override
  String get healthChartHourlyTotal => '此时段的合计值。';

  @override
  String get healthChartHourlyAverage => '此时段的平均值。';

  @override
  String get healthChartBreathsUnit => '次/分钟';

  @override
  String get healthChartStepUnit => '步';

  @override
  String get healthChartFlightUnit => '层';

  @override
  String get healthChartMinuteUnit => '分钟';

  @override
  String get healthChartBeatUnit => '次/分钟';

  @override
  String get healthGlucoseExport => '导出葡萄糖读数';

  @override
  String get healthChartIntro =>
      '打开应用时自动刷新过去 24 小时的数据，在前台运行时每 5 分钟刷新一次。这些数据不会存入日志。';

  @override
  String get healthChartSleep => '睡眠';

  @override
  String get healthChartWorkout => '体能训练';

  @override
  String get healthChartRefreshing => '正在刷新…';

  @override
  String get healthChartAuthorizing => '正在等待授权…';

  @override
  String get healthChartAuthorizationTimeout => '授权请求超时。请检查健康数据访问权限后重试。';

  @override
  String get healthChartRefresh => '刷新图表';

  @override
  String get healthChartEmpty => '过去 24 小时内没有可访问的数据。请检查共享设置。';

  @override
  String get healthChartUnavailable => '此设备无法使用 Apple 健康。';

  @override
  String get healthChartFailed => '无法刷新。请解锁手机后重试。';

  @override
  String get healthChartSaveFailed => '无法保存此选项。请在重新打开应用前检查系统权限。';

  @override
  String get healthChartEventsHidden => '如要显示这些时段，请在“设置 → 设计”中打开“在图表中显示事件”。';

  @override
  String get healthChartReadOnly => '只读。请在 Apple 健康中管理此记录。';

  @override
  String get healthChartSleepDetail =>
      '间隔不超过 30 分钟的睡眠阶段合并为一次睡眠。间隔时间和标为“卧床”的记录不计入睡眠时长。';

  @override
  String get healthChartWorkoutDetail => '起止时间相同的训练仅显示一次。其他训练分别显示。';

  @override
  String get healthChartPermissions => '勾选项表示你希望在图表中显示的数据。请在“健康”应用中管理读取权限。';

  @override
  String get chartMissingReading => '此时无读数';

  @override
  String get appleHealthExportDescription =>
      '开启导出并点按“立即同步”，即可将已确认的传感器葡萄糖读数和时间戳发送到 Apple 健康。显示调整不影响导出值。同步中断后重试可能会产生重复样本。';

  @override
  String get appleHealthOnlyOnIos => 'Apple 健康仅适用于 iOS。';

  @override
  String get appleHealthDisabledWithSimulatedData =>
      '使用模拟或虚拟传感器数据时，Apple 健康导出已禁用。';

  @override
  String get exportToAppleHealth => '导出到 Apple 健康';

  @override
  String get neverSynced => '从未同步';

  @override
  String lastSyncedAt(String time) {
    return '上次同步：$time';
  }

  @override
  String get syncNow => '立即同步';

  @override
  String get appleHealthExportUnavailableInThisMode => '此模式下无法使用 Apple 健康导出。';

  @override
  String get appleHealthAccessNotGranted => '未获得 Apple 健康访问权限。';

  @override
  String get turnOnAppleHealthBeforeSyncing => '请先开启 Apple 健康导出，再同步。';

  @override
  String appleHealthSyncedReadings(int count) {
    return '已同步 $count 条读数。';
  }

  @override
  String appleHealthSyncPartial(int count) {
    return '已同步 $count 条读数，随后导出已停止。';
  }

  @override
  String appleHealthSyncPartialWithReason(int count, String reason) {
    return '已同步 $count 条读数，随后导出已停止：$reason';
  }

  @override
  String get appleHealthAlreadyUpToDate => '已是最新状态。';

  @override
  String get appleHealthExportFailed => '导出失败。';

  @override
  String get appleHealthSampleRejected => 'HealthKit 拒绝了一个葡萄糖样本。';

  @override
  String get appleHealthCouldNotSaveSample => 'Apple 健康无法保存一个葡萄糖样本。';

  @override
  String get appleHealthExportCouldNotComplete => '无法完成 Apple 健康导出。';

  @override
  String get appleHealthWritesDisabled => '此模式下已禁用 Apple 健康写入。';

  @override
  String get macosWelcomeTitle => 'Mac 版 OpenGlucose';

  @override
  String get macosWelcomeBody =>
      '使用示例读数查看血糖趋势。无需连接传感器即可体验示例仪表盘。传感器兼容性取决于 Mac 机型和传感器固件。';

  @override
  String get macosWelcomeContinue => '继续使用 OpenGlucose';

  @override
  String get macosMenuBarAdjusted => '已调整';

  @override
  String get macosWelcomeSaveFailed => '无法保存你的选择，请重试。';

  @override
  String get macosPreviewLimitations => 'macOS 功能限制';

  @override
  String get macosTransportPreview => 'Mac 上的蓝牙连接';

  @override
  String get macosTransportPreviewDescription =>
      '仅在一台 Mac 上使用一个传感器测试了同步功能。其他配置尚未验证。“解除传感器配对”是一项实验性功能。OpenGlucose 无法移除系统蓝牙绑定。';

  @override
  String get messageWarmupTitle => '预热中';

  @override
  String get messageWarmupBody => '传感器预热完成后将显示读数。';

  @override
  String get messageTapReadingTitle => '提示';

  @override
  String get messageTapReadingBody => '点按图表中的数据点可查看准确读数和时间。';

  @override
  String get scenarioWarmup => '预热';

  @override
  String get scenarioActiveNormal => '正常运行';

  @override
  String get scenarioActiveHigh => '运行中——高值（提醒）';

  @override
  String get scenarioActiveLow => '运行中——低值（提醒）';

  @override
  String get scenarioRapidRise => '快速上升';

  @override
  String get scenarioRapidFall => '快速下降';

  @override
  String get scenarioExpiringSoon => '即将到期';

  @override
  String get scenarioExpired => '已到期';

  @override
  String get scenarioSignalLoss => '信号丢失';

  @override
  String get scenarioDisconnected => '已断开连接';

  @override
  String get scenarioMultiSensorHistory => '多传感器历史记录';

  @override
  String get scenarioError => '出错';

  @override
  String get scenarioWarmupDescription => '处于约 1 小时的预热期间，尚无读数。';

  @override
  String get scenarioActiveNormalDescription => '葡萄糖处于健康范围内，轻微波动。';

  @override
  String get scenarioActiveHighDescription => '持续高葡萄糖，会触发高值提醒。';

  @override
  String get scenarioActiveLowDescription => '持续低葡萄糖，会触发低值提醒。';

  @override
  String get scenarioRapidRiseDescription => '葡萄糖快速上升（上升趋势）。';

  @override
  String get scenarioRapidFallDescription => '葡萄糖快速下降（下降趋势）。';

  @override
  String get scenarioExpiringSoonDescription => '15 天传感器还剩数小时。';

  @override
  String get scenarioExpiredDescription => '传感器已到期——结束会话状态。';

  @override
  String get scenarioSignalLossDescription => '已连接但信号丢失——读数已过时。';

  @override
  String get scenarioDisconnectedDescription => '已断开连接，但保留最后已知数据。';

  @override
  String get scenarioMultiSensorHistoryDescription => '当前传感器与此前传感器保留的历史记录。';

  @override
  String get scenarioErrorDescription => '严重错误，没有可用数据。';

  @override
  String get glanceNow => '当前';

  @override
  String get glanceTrends => '趋势';

  @override
  String get glanceLog => '日志';

  @override
  String get glanceInRange => '范围内';

  @override
  String get glanceHigh => '高于范围';

  @override
  String get glanceLow => '低于范围';

  @override
  String get glanceDelayed => '读数延迟';

  @override
  String get glanceUnknownTime => '时间未知';

  @override
  String get glanceFuture => '请检查读数时间';

  @override
  String get glanceHistory => '历史';

  @override
  String get glanceDesign => '外观设计';

  @override
  String get glanceDesignCaption => '外观、文字和图表';

  @override
  String get glanceMode => '外观';

  @override
  String get glanceLight => '浅色';

  @override
  String get glanceDark => '深色';

  @override
  String get glanceSystem => '跟随系统';

  @override
  String get glanceText => '文字大小';

  @override
  String get glanceStandard => '标准';

  @override
  String get glanceLarge => '大';

  @override
  String get glanceLarger => '更大';

  @override
  String get glanceDefaultWindow => '默认时间范围';

  @override
  String get glanceRangeBand => '突出显示参考范围';

  @override
  String get glanceRangeColors => '葡萄糖状态颜色';

  @override
  String get glanceEventColors => '事件颜色';

  @override
  String get glanceEvents => '在图表中显示事件';

  @override
  String get glanceSaveError => '无法保存外观设置。';

  @override
  String get glanceAdjusted => '已调整';

  @override
  String get glanceDemo => '演示';

  @override
  String get glanceReturn => '返回最新读数';

  @override
  String get glanceSteady => '平稳';

  @override
  String get glanceRising => '上升';

  @override
  String get glanceFalling => '下降';

  @override
  String get glanceSample => '示例数据';

  @override
  String get glanceReset => '重置外观设置';

  @override
  String get glanceSyncing => '同步中';

  @override
  String get chartNoReadings => '此时段暂无读数';

  @override
  String get chartMorePeriods => '更多时间范围';

  @override
  String get chartProvisional => '暂定读数';

  @override
  String chartEventGroup(int count) {
    return '$count 个事件';
  }

  @override
  String get peakAtSelection => '峰值时';

  @override
  String get peakIntervalEndHint => '对于睡眠和运动，此时间为结束时间。';

  @override
  String get peakUnlabeledRise => '未标记的上升';

  @override
  String peakRise(String change, String duration) {
    return '$duration内 $change';
  }

  @override
  String peakTimeBefore(String duration) {
    return '峰值前 $duration';
  }

  @override
  String get fastingTitle => '禁食';

  @override
  String get fastingEatingWindow => '进食窗口';

  @override
  String fastingElapsed(String duration) {
    return '已禁食 $duration';
  }

  @override
  String fastingAbout(String duration) {
    return '已禁食约 $duration';
  }

  @override
  String fastingUpTo(String duration) {
    return '最多已禁食 $duration';
  }

  @override
  String fastingOpens(String time) {
    return '$time 起可进食';
  }

  @override
  String fastingCloses(String time) {
    return '可进食至 $time';
  }

  @override
  String get fastingUnknown => '记录上一餐';

  @override
  String get fastingLow => '低于您的范围';

  @override
  String get fastingLowDetail => '禁食计时已隐藏';

  @override
  String fastingGoal(String duration) {
    return '目标 $duration';
  }

  @override
  String fastingSince(String time) {
    return '上次进食 $time';
  }

  @override
  String get fastingGuess => '根据葡萄糖上升估算';

  @override
  String get fastingReview => '不是进食？查看这次上升';

  @override
  String get fastingGap => '部分读数缺失，您之后可能还吃过东西。';

  @override
  String get fastingStarts => '开始时间';

  @override
  String get fastingPossibleMeal => '可能进食';

  @override
  String fastingDetect(String limit) {
    return '即使低于 $limit，明显的血糖上升也可能改变预估的禁食时长。轻点“？”确认是否进食。未引起血糖上升的餐食请手动记录。';
  }

  @override
  String get fastingSafety => '禁食可能导致低血糖。如果您正在使用糖尿病药物、已怀孕或曾患进食障碍，请先咨询医生。';

  @override
  String get fastingOff => '关闭';

  @override
  String peakAsk(String value) {
    return '上升至 $value。添加发生了什么';
  }

  @override
  String get peakEarlier => '提前 5 分钟';

  @override
  String get peakLater => '延后 5 分钟';

  @override
  String get peakNotFood => '我没有进食';

  @override
  String get peakNotFoodNote => '未进食时上升';

  @override
  String get peakUndo => '撤销';

  @override
  String peakEventAt(String time) {
    return '事件时间 $time';
  }

  @override
  String get peakTitle => '峰值';

  @override
  String peakPosition(int index, int count) {
    return '第 $index 个峰值，共 $count 个';
  }

  @override
  String get peakPrevious => '上一个峰值';

  @override
  String get peakNext => '下一个峰值';

  @override
  String get peakEventSaved => '事件已保存到日志。';

  @override
  String peakChange(String change, String start, String time) {
    return '与 $time 的 $start 相比，变化为 $change';
  }

  @override
  String get journalAddEvent => '添加事件';

  @override
  String get mealName => '餐食名称';

  @override
  String get mealCarbs => '碳水化合物';

  @override
  String get mealCalories => '热量';

  @override
  String get mealFieldsOptional => '所有字段均可留空。';

  @override
  String get mealInvalidAmount => '请输入不小于 0 的数字。';

  @override
  String get mealAddFavorite => '添加到常用餐食';

  @override
  String get mealRemoveFavorite => '从常用餐食中移除';

  @override
  String get mealFavorite => '常用餐食';

  @override
  String get journalMeal => '用餐';

  @override
  String get mealGlucoseTitle => '本餐前后的葡萄糖';

  @override
  String get mealGlucoseBaseline => '餐前 30 分钟均值';

  @override
  String get mealGlucosePeak => '餐后 2 小时内最高值';

  @override
  String get mealGlucoseChange => '与餐前均值之差';

  @override
  String get mealGlucoseWaiting => '请在餐后两小时再查看。';

  @override
  String get mealGlucoseInsufficient => '本餐前后已确认的读数不足，或数据有缺失。';

  @override
  String get mealGlucoseCaveat => '仅凭时间先后无法判断变化的原因。';

  @override
  String get mealGlucoseAtPeak => '最高值时间';

  @override
  String get mealGlucoseOverlap => '这段时间还记录了其他餐次。';

  @override
  String get journalExercise => '运动';

  @override
  String get journalSleep => '睡眠';

  @override
  String get journalCoffee => '咖啡';

  @override
  String get journalMood => '心情';

  @override
  String get journalNote => '备注';

  @override
  String get journalEvent => '事件';

  @override
  String get journalEvents => '事件';

  @override
  String get chartWindowEvents => '查看此时间段内的事件';

  @override
  String get journalDelete => '删除';

  @override
  String get journalDeleteQuestion => '删除此事件？';

  @override
  String get journalLoadError => '无法打开日志。';

  @override
  String get journalSaveError => '无法保存事件，请重试。';

  @override
  String get journalDeleteError => '无法删除事件，请重试。';

  @override
  String get journalEmpty => '暂无事件';

  @override
  String get journalStart => '开始';

  @override
  String get journalEnd => '结束';

  @override
  String get journalTime => '时间';

  @override
  String get journalInvalidRange => '结束时间必须晚于开始时间。';

  @override
  String get journalFuture => '请选择已过去的时间。';

  @override
  String get copyPreviousMeal => '复制之前的餐食';

  @override
  String get previousMeals => '之前的餐食';

  @override
  String get mealFavorites => '收藏';

  @override
  String get recentMeals => '最近的餐食';

  @override
  String get searchMeals => '搜索餐食';

  @override
  String get noMatchingMeals => '没有匹配的餐食';

  @override
  String get noMealsToCopy => '暂无可复制的餐食';

  @override
  String get journalToday => '今天';

  @override
  String get journalFilter => '按事件类型筛选';

  @override
  String get journalAllEvents => '全部事件';

  @override
  String get journalSample => '仅供演示 · 更改不会保存';

  @override
  String get journalMoodPrompt => '此刻心情如何？';

  @override
  String get journalNotePrompt => '写备注';

  @override
  String get journalInvalidTime => '本地时间无效，请选择其他时间。';

  @override
  String get trendsProfile => '每日概况';

  @override
  String get trendsDetails => '详情';

  @override
  String get trendsDailyDescription =>
      '按当地时间每半小时统计中位数。阴影表示每日数据中居中的 50% 和 90%，空白表示缺少数据。';

  @override
  String get trendsDayDescription => '过去 24 小时内每半小时的葡萄糖中位数。空白表示缺少数据。';

  @override
  String get trendsDayCandlesDescription =>
      '每半小时显示读数的中位数。箱体表示中间 50% 的读数，上下须线表示中间 90% 的读数。空白表示缺少数据。';

  @override
  String get trendsDailyCandlesDescription =>
      '每半小时显示各日中位数的中位数。箱体表示中间 50% 的每日中位数，上下须线表示中间 90% 的每日中位数。空白表示缺少数据。';

  @override
  String get trendsAdjusted => '已应用显示校正';

  @override
  String trendsRangeSummary(int below, int inside, int above) {
    return '低于范围 $below% · 范围内 $inside% · 高于范围 $above%';
  }

  @override
  String get trendsEmpty => '此时间段内的历史数据还不够。';

  @override
  String get betaLabel => '测试版';

  @override
  String betaPossibleSensor(String family) {
    return '可能是 $family 传感器';
  }

  @override
  String get betaServicesOnly => '仅检查蓝牙连接，无法读取血糖值或历史记录。';

  @override
  String get betaDiscoveryOnly => '仅支持发现，应用无法连接此传感器。';

  @override
  String get betaCheckConnection => '检查连接';

  @override
  String betaCheckTitle(String family) {
    return '检查与 $family 的连接？';
  }

  @override
  String get betaCheckWarning => '此功能尚在测试中，可能存在错误，也可能中断其他接收器的连接。请仅检查自己的传感器。';

  @override
  String get betaCheckScope =>
      'OpenGlucose 会短暂连接设备，检查蓝牙服务后断开。不会读取葡萄糖读数或历史记录。请勿将检查结果用于医疗决策。';

  @override
  String get betaChecking => '正在检查连接…';

  @override
  String get betaCheckMatched => '已找到预期的蓝牙服务。这并不能确认设备型号，也不表示可以读取葡萄糖读数。';

  @override
  String get betaCheckMismatch => '蓝牙服务不匹配。此设备可能是其他型号。';

  @override
  String get betaCheckFailed => '未能完成检查。请检查蓝牙并将传感器放在附近。';

  @override
  String get betaCheckUnavailable => '此设备已无法检查。请重新扫描。';

  @override
  String get trendsCoverageHint => '满足所有最低要求后即可查看趋势。';

  @override
  String get trendsCoverageSpan => '首条至末条读数的时间跨度';

  @override
  String trendsGapSummary(int count, String threshold, String longest) {
    return '$count 处读数间隔 ≥ $threshold · 最长 $longest';
  }

  @override
  String trendsGapDescription(int count, String threshold, String longest) {
    return '读数之间有 $count 处间隔达到或超过 $threshold，最长间隔为 $longest。';
  }

  @override
  String trendsCoverageValue(String current, String minimum) {
    return '已记录 $current，最低要求为 $minimum。';
  }

  @override
  String trendsCoverageMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get betaMultipleNearby => '发现多个匹配的设备。请远离其他传感器，然后重新扫描。';

  @override
  String get sensorQrScan => '扫描包装二维码';

  @override
  String get sensorQrHint => '将传感器包装上的一个二维码置于画面中央。';

  @override
  String get sensorQrUnsupported =>
      '此二维码不包含 OpenGlucose 可用的序列号。请改为核对标签上的最后四位字符。';

  @override
  String get sensorQrDenied => '相机权限已关闭。请在系统设置中允许访问，或自行核对标签。';

  @override
  String get sensorQrFailed => '无法扫描二维码。请重试，或自行核对标签。';

  @override
  String get sensorQrMissing => '未找到传感器';

  @override
  String get sensorQrMatched => '已找到传感器';

  @override
  String get sensorQrNoMatch => '附近没有与此序列号匹配的传感器。请靠近传感器后重试。';

  @override
  String get sensorQrConfirm => '序列号匹配。要连接此传感器吗？';

  @override
  String get libreNfcAction => '检查 Libre 传感器';

  @override
  String get libreNfcHold => '将手机顶部贴近传感器并保持不动。';

  @override
  String get libreNfcFound =>
      '这是 FreeStyle Libre 2 传感器（Gen1）。OpenGlucose 目前还无法读取其葡萄糖数据。';

  @override
  String get libreNfcOff => 'NFC 已关闭。请在系统设置中打开后重试。';

  @override
  String get libreNfcUnsupported => '此传感器或手机不支持该检查。';

  @override
  String get libreNfcFailed => '无法读取传感器。请保持手机不动并重试。';

  @override
  String get libreNfcScope => '此测试版检查仅读取传感器型号，不会启动传感器、更改其连接或读取葡萄糖数据。';

  @override
  String get betaModelScope => '如果传感器提供型号名称和固件版本，检查结果会显示这些信息。';

  @override
  String betaModelReported(String model) {
    return '传感器报告的型号为 $model。这不会启用葡萄糖读数。';
  }

  @override
  String get signalCleanupTitle => '信号处理';

  @override
  String get signalCleanupOff => '关闭';

  @override
  String get signalCleanupSpikes => '去除尖峰';

  @override
  String get signalCleanupSmooth => '平滑';

  @override
  String get signalCleanupOffHint => '显示每个读数，不做信号处理。';

  @override
  String get signalCleanupSpikesHint => '跳过与前后读数明显不符的单个读数。低于参考范围的数值不会改变。';

  @override
  String get signalCleanupSmoothHint => '去除单个尖峰并减少曲线噪声。低于参考范围的数值不会改变。';

  @override
  String get signalCleanupCandles => 'K 线图始终显示原始读数。';

  @override
  String get signalCleanupActive => '曲线已处理，读数未更改。';

  @override
  String get trialUnavailable => '缺少餐食或时间无效。请检查日志。';

  @override
  String get trialSeparateDays => '请选择不同日期且读数时段不重叠的两餐。';

  @override
  String get trialMixedSources => '两餐的读数来源不同。请选择读数来源相同的餐食。';

  @override
  String get trialChartTitle => '与餐前 30 分钟平均值的差值';

  @override
  String get trialFirstBite => '第一口';

  @override
  String get trialPeakChange => '前两小时的峰值变化';

  @override
  String get trialDifference => '峰值变化之差（B − A）';

  @override
  String get trialRepeats => '可比较的组数';

  @override
  String get trialAverageDifference => '平均差值（B − A）';

  @override
  String get trialSmallerCount => 'B 变化较小的组数';

  @override
  String get trialNoCause => '两天的其他差异也会影响读数。请重复两餐，观察是否出现相同规律。';

  @override
  String get sleepReviewEmpty =>
      '请记录最近 14 天内至少两天的睡眠。每次至少睡眠 3 小时，且已确认的读数间隔不超过 15 分钟。每晚还需至少有连续 10 分钟的读数间隔不超过 5 分钟。';

  @override
  String get sleepReviewRepeated => '多个夜晚的读数低于你的范围';

  @override
  String get sleepReviewNoPattern => '现有睡眠记录中未发现反复下降';

  @override
  String get sleepReviewCount => '出现下降的夜晚数 / 比较的夜晚数';

  @override
  String get sleepReviewRule => '下降指在记录的睡眠期间，读数连续至少 10 分钟低于参考下限。';

  @override
  String get sleepReviewCaution => '睡眠时传感器受压可能影响读数。仅凭下降无法判断原因。';

  @override
  String get sleepReviewChart => '入睡后经过的时间';

  @override
  String get sleepReviewMinimum => '最低读数';

  @override
  String get experimentReminderBody => '下一步已就绪。';

  @override
  String get expWalk => '午餐后散步';

  @override
  String get expOrder => '同一餐，不同顺序';

  @override
  String get expBreakfast => '两种早餐';

  @override
  String get expMeditate => '静心五分钟';

  @override
  String get expSquats => '午餐前深蹲';

  @override
  String get expMorning => '晨间回顾';

  @override
  String get expSuggested => '为你推荐';

  @override
  String get expMore => '更多尝试';

  @override
  String get expSeePlan => '查看计划';

  @override
  String get expUsual => '照常';

  @override
  String get expTogether => '混合进食';

  @override
  String get expLast => '最后吃主食';

  @override
  String get expBreakfastA => '平时的早餐';

  @override
  String get expBreakfastB => '另一种早餐';

  @override
  String get expQuiet => '冥想 5 分钟';

  @override
  String get expReps => '10 次深蹲';

  @override
  String get expStroll => '步行 10 分钟';

  @override
  String get expWalkHelp => '另一天重复同样的午餐。如果适合你，第二次午餐后步行 10 分钟。';

  @override
  String get expOrderHelp => '保持分量相同。第一天混合进食。另一天先吃蔬菜和蛋白质，最后吃淀粉类食物。';

  @override
  String get expBreakfastHelp => '在不同日期比较两种熟悉的早餐。尽量保持时间和其他习惯一致。';

  @override
  String get expMeditateHelp => '另一天重复同一餐。第二次餐后尝试静坐冥想五分钟。';

  @override
  String get expSquatsHelp => '另一天重复同样的午餐。如果你平时能轻松完成深蹲，在第二次午餐前尝试做 10 次。';

  @override
  String get expRepeatHint => '你已多次记录这道餐食。';

  @override
  String get expPlanStart => '开始实验';

  @override
  String get expUseMeal => '使用之前的餐食';

  @override
  String get expConfirmA => '这餐符合 A 的条件。';

  @override
  String get expNoActivity => '这餐前后我没有做这项活动。';

  @override
  String get expLogA => '记录第一餐';

  @override
  String get expLogB => '记录第二餐';

  @override
  String get expFirstHint => '记录第一口的时间。重复同一餐时请使用相同的名称。';

  @override
  String get expMealMismatch => '请核对餐食名称和分量是否符合计划。';

  @override
  String get expNextDay => '请另一天回来记录餐食 B。';

  @override
  String get expStartActivity => '开始活动';

  @override
  String get expFinishActivity => '结束并记录';

  @override
  String get expActive => '进行中';

  @override
  String get expActivityLimit => '活动不在计划时间内。请重复 B，已有记录将保留。';

  @override
  String get expNext => '下一步';

  @override
  String get expReminder => '第一口后 20 分钟提醒我';

  @override
  String get expReminderFailed => '无法设置提醒。请打开“现在”继续。';

  @override
  String get expReminderCancelFailed => '无法取消提醒，请重试。';

  @override
  String get expStop => '停止实验';

  @override
  String get expKeepLog => '餐食和已完成的活动将保留在日志中。';

  @override
  String get expRepeat => '重复这组实验';

  @override
  String get expRetryB => '重复 B';

  @override
  String get expResults => '对比结果';

  @override
  String get expCompare => '查看对比';

  @override
  String get expForget => '移除对比';

  @override
  String get expChanged => '关联记录缺失或已更改。请先检查日志，然后重复实验。';

  @override
  String get expTiming => '尽量在每天相同的时间进餐。图表对比每餐后两小时。';

  @override
  String get expPause => '稍后继续';

  @override
  String get expMindfulness => '冥想';

  @override
  String get expWalking => '散步';

  @override
  String get expSquatting => '深蹲';
}
