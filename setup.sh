#!/bin/bash
set -e
mkdir -p app/src/main/java/com/paxta/app app/src/main/res/raw app/src/main/res/xml app/src/main/res/values
for f in paxta nobru horadoshow taporra everson; do cp $f.mp4 app/src/main/res/raw/$f.mp4; done

cat > settings.gradle.kts <<'EOF'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "Paxta"
include(":app")
EOF

cat > build.gradle.kts <<'EOF'
plugins { id("com.android.application") version "8.5.2" apply false }
EOF

cat > app/build.gradle.kts <<'EOF'
plugins { id("com.android.application") }
android {
    namespace = "com.paxta.app"
    compileSdk = 34
    defaultConfig {
        applicationId = "com.paxta.app"
        minSdk = 26
        targetSdk = 34
        versionCode = 1
        versionName = "1.0"
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
EOF

cat > app/src/main/AndroidManifest.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application android:label="@string/app_name">
        <activity android:name=".MainActivity" android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity>
        <service android:name=".PastaService"
            android:exported="true"
            android:label="@string/app_name"
            android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE">
            <intent-filter>
                <action android:name="android.accessibilityservice.AccessibilityService"/>
            </intent-filter>
            <meta-data android:name="android.accessibilityservice"
                android:resource="@xml/service_config"/>
        </service>
    </application>
</manifest>
EOF

cat > app/src/main/res/xml/service_config.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<accessibility-service xmlns:android="http://schemas.android.com/apk/res/android"
    android:accessibilityEventTypes="typeViewTextChanged"
    android:accessibilityFeedbackType="feedbackGeneric"
    android:notificationTimeout="100"
    android:description="@string/service_desc" />
EOF

cat > app/src/main/res/values/strings.xml <<'EOF'
<resources>
    <string name="app_name">Paxta</string>
    <string name="service_desc">Mostra memes em vídeo quando você digita certas palavras.</string>
</resources>
EOF

cat > app/src/main/java/com/paxta/app/MainActivity.java <<'EOF'
package com.paxta.app;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.provider.Settings;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

public class MainActivity extends Activity {
    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL);
        l.setGravity(Gravity.CENTER);
        l.setPadding(48, 48, 48, 48);
        TextView t = new TextView(this);
        t.setTextSize(18);
        t.setText("Ative o serviço “Paxta” em Acessibilidade. Depois é só digitar paxta, nobru, maromba, porra ou entendi em qualquer app.");
        Button btn = new Button(this);
        btn.setText("Abrir Acessibilidade");
        btn.setOnClickListener(v -> startActivity(new Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)));
        l.addView(t);
        l.addView(btn);
        setContentView(l);
    }
}
EOF

cat > app/src/main/java/com/paxta/app/PastaService.java <<'EOF'
package com.paxta.app;

import android.accessibilityservice.AccessibilityService;
import android.graphics.PixelFormat;
import android.net.Uri;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.view.accessibility.AccessibilityEvent;
import android.widget.FrameLayout;
import android.widget.TextView;
import android.widget.VideoView;
import java.text.Normalizer;

public class PastaService extends AccessibilityService {
    private WindowManager wm;
    private View overlay;
    private long last = 0;
    private String lastText = "";

    private static final String[] WORDS = {"paxta", "nobru", "maromba", "porra", "entendi"};
    private static final int[] VIDEOS = {R.raw.paxta, R.raw.nobru, R.raw.horadoshow, R.raw.taporra, R.raw.everson};

    private static int count(String t, String w) {
        int n = 0, i = 0;
        while ((i = t.indexOf(w, i)) >= 0) { n++; i += w.length(); }
        return n;
    }

    @Override
    public void onAccessibilityEvent(AccessibilityEvent e) {
        if (e.getEventType() != AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED) return;
        StringBuilder sb = new StringBuilder();
        for (CharSequence c : e.getText()) if (c != null) sb.append(c).append(' ');
        String t = Normalizer.normalize(sb.toString().toLowerCase(), Normalizer.Form.NFD)
                .replaceAll("\\p{M}", "");
        String prev = lastText;
        lastText = t;
        if (overlay != null || System.currentTimeMillis() - last < 1500) return;
        for (int i = 0; i < WORDS.length; i++) {
            if (count(t, WORDS[i]) > count(prev, WORDS[i])) { show(VIDEOS[i]); return; }
        }
    }

    private void show(int res) {
        wm = (WindowManager) getSystemService(WINDOW_SERVICE);
        float d = getResources().getDisplayMetrics().density;
        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(0xFF000000);

        VideoView v = new VideoView(this);
        v.setVideoURI(Uri.parse("android.resource://" + getPackageName() + "/" + res));
        v.setOnCompletionListener(m -> hide());
        v.setOnErrorListener((m, w, x) -> { hide(); return true; });
        root.addView(v, new FrameLayout.LayoutParams(-1, -1));

        TextView x = new TextView(this);
        x.setText("✕");
        x.setTextColor(0xFFFFFFFF);
        x.setBackgroundColor(0x99000000);
        x.setPadding((int) (8 * d), (int) (2 * d), (int) (8 * d), (int) (2 * d));
        x.setOnClickListener(a -> hide());
        root.addView(x, new FrameLayout.LayoutParams(-2, -2, Gravity.TOP | Gravity.END));

        WindowManager.LayoutParams p = new WindowManager.LayoutParams(
                (int) (260 * d), (int) (146 * d),
                WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
                PixelFormat.TRANSLUCENT);
        p.gravity = Gravity.BOTTOM | Gravity.END;
        p.x = (int) (12 * d);
        p.y = (int) (90 * d);
        wm.addView(root, p);
        overlay = root;
        v.start();
    }

    private void hide() {
        if (overlay != null) {
            try { wm.removeView(overlay); } catch (Exception ignored) {}
            overlay = null;
            last = System.currentTimeMillis();
        }
    }

    @Override public void onInterrupt() { hide(); }
    @Override public void onDestroy() { hide(); super.onDestroy(); }
}
EOF
echo "projeto gerado"
