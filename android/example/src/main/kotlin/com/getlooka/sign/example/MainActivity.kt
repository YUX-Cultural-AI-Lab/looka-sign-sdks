package com.getlooka.sign.example

import android.os.Bundle
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import androidx.activity.ComponentActivity
import com.getlooka.sign.LookaSign
import com.getlooka.sign.SignRequest

/** Paste a signUrl created by your server, then sign. Real apps get the link from their backend. */
class MainActivity : ComponentActivity() {

    private lateinit var output: TextView

    private val sign = registerForActivityResult(LookaSign.Contract()) { result ->
        // A hint only: ask your server to confirm before acting on SIGNED.
        output.text = "${result.status}\nrequestId=${result.requestId}\nexternalRef=${result.externalRef}\nreason=${result.reason}"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val url = EditText(this).apply { hint = "signUrl"; tag = "signUrl" }
        output = TextView(this).apply { tag = "result" }
        val open = Button(this).apply {
            text = "Sign"
            setOnClickListener { sign.launch(SignRequest(url.text.toString().trim())) }
        }
        setContentView(LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(48, 160, 48, 48)
            addView(url)
            addView(open)
            addView(output)
        })
        intent.getStringExtra("signUrl")?.let { url.setText(it) }
    }
}
