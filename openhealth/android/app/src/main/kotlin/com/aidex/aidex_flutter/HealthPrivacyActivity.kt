package com.aidex.aidex_flutter

import android.app.Activity
import android.os.Bundle
import android.widget.ScrollView
import android.widget.TextView

/** Health Connect can open this page without starting Flutter or a sensor session. */
class HealthPrivacyActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val strings = NativeStrings.inLanguage(this, NativeStrings.preferredLanguage(this))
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
