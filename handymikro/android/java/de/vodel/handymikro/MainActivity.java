package de.vodel.handymikro;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.net.wifi.WifiManager;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/** Hülle um die Oberfläche in assets/www. Brücke zur Seite: window.HandyMikroNativ (siehe app.js). */
public class MainActivity extends Activity {
    private WebView web;
    private Mikrofon mikro;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        mikro = new Mikrofon(this);
        web = new WebView(this);
        web.setBackgroundColor(0xff070c11);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setAllowFileAccess(true);           // nur die eigenen Dateien aus dem Paket
        s.setAllowContentAccess(false);
        s.setGeolocationEnabled(false);
        s.setTextZoom(100);
        String version = "1";
        try { version = getPackageManager().getPackageInfo(getPackageName(), 0).versionName; } catch (Exception e) { /* bleibt 1 */ }
        s.setUserAgentString(s.getUserAgentString() + " HandyMikroApp/" + version);
        web.setWebViewClient(new WebViewClient() {
            // Die App zeigt nur ihre eigene Seite
            @Override public boolean shouldOverrideUrlLoading(WebView v, String url) { return !url.startsWith("file:///android_asset/www/"); }
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return !r.getUrl().toString().startsWith("file:///android_asset/www/"); }
        });
        web.addJavascriptInterface(new Bruecke(), "HandyMikroNativ");
        android.widget.FrameLayout rahmen = new android.widget.FrameLayout(this);
        rahmen.setBackgroundColor(0xff070c11);
        rahmen.addView(web);
        // ab Android 15 zeichnen Apps unter Leisten, Kameraloch und Tastatur: Rand selbst freihalten
        if (Build.VERSION.SDK_INT >= 35) rahmen.setOnApplyWindowInsetsListener(new View.OnApplyWindowInsetsListener() {
            @Override public WindowInsets onApplyWindowInsets(View v, WindowInsets i) {
                int l = i.getSystemWindowInsetLeft(), o = i.getSystemWindowInsetTop(), r = i.getSystemWindowInsetRight(), u = i.getSystemWindowInsetBottom();
                try { // Kameraloch: Klasse gibt es erst ab Android 9, übersetzt wird gegen Android 6
                    Object k = WindowInsets.class.getMethod("getDisplayCutout").invoke(i);
                    if (k != null) {
                        l = Math.max(l, (Integer) k.getClass().getMethod("getSafeInsetLeft").invoke(k));
                        r = Math.max(r, (Integer) k.getClass().getMethod("getSafeInsetRight").invoke(k));
                    }
                } catch (Exception e) { /* ohne Kameraloch */ }
                v.setPadding(l, o, r, u);
                return i.consumeSystemWindowInsets();
            }
        });
        setContentView(rahmen);
        web.loadUrl("file:///android_asset/www/index.html");
    }

    private void js(final String code) {
        runOnUiThread(new Runnable() { public void run() { if (web != null) web.evaluateJavascript(code, null); } });
    }

    @Override public void onRequestPermissionsResult(int nr, String[] was, int[] wie) {
        if (nr == 1) js("nativMikro(" + (wie.length > 0 && wie[0] == PackageManager.PERMISSION_GRANTED) + ")");
    }

    // Im Hintergrund bekommt eine App keinen Ton: anhalten und danach fortsetzen
    @Override protected void onStop() { super.onStop(); mikro.stopp(); }
    @Override protected void onRestart() { super.onRestart(); js("nativZurueck()"); }
    @Override protected void onDestroy() { mikro.stopp(); web.destroy(); web = null; super.onDestroy(); }
    @Override public void onBackPressed() {
        web.evaluateJavascript("nativRueck()", new android.webkit.ValueCallback<String>() {
            public void onReceiveValue(String v) { if (!"true".equals(v)) moveTaskToBack(true); }
        });
    }

    private final class Bruecke {
        @JavascriptInterface public void suchen() {
            new Thread(new Runnable() { public void run() {
                WifiManager w = (WifiManager) getApplicationContext().getSystemService(Context.WIFI_SERVICE);
                WifiManager.MulticastLock l = w == null ? null : w.createMulticastLock("handymikro-suche");
                if (l != null) l.acquire();
                String liste = Netz.suchen().toString();
                if (l != null) l.release();
                js("nativGefunden(" + liste.replace("\u2028", " ").replace("\u2029", " ") + ")");
            } }, "Suche").start();
        }
        @JavascriptInterface public boolean mikroErlaubt() { return checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED; }
        @JavascriptInterface public void mikroFragen() { requestPermissions(new String[] {Manifest.permission.RECORD_AUDIO}, 1); }
        @JavascriptInterface public String start(String ip, int port, String token) {
            try { mikro.start(ip, port, token); } catch (Exception e) { return String.valueOf(e.getMessage()); }
            wach(true);
            return "";
        }
        @JavascriptInterface public void stopp() { mikro.stopp(); wach(false); }
        @JavascriptInterface public void stumm(boolean s) { mikro.stumm(s); }
        @JavascriptInterface public float pegel() { return mikro.pegel(); }
        private void wach(final boolean an) {
            runOnUiThread(new Runnable() { public void run() {
                if (an) getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
            } });
        }
    }
}
