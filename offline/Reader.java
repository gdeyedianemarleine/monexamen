package ci.missionbepcbac.offline;

import android.app.Activity;
import android.os.Bundle;
import android.view.View;
import android.webkit.WebView;
import android.webkit.WebSettings;
import android.webkit.WebViewClient;
import android.webkit.WebResourceRequest;

public final class Reader extends Activity {
    private WebView reader;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        reader = new WebView(this);
        reader.setSaveEnabled(false);
        if (android.os.Build.VERSION.SDK_INT >= 26) {
            reader.setImportantForAutofill(View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS);
        }
        WebSettings settings = reader.getSettings();
        settings.setBlockNetworkLoads(true);
        settings.setAllowContentAccess(false);
        settings.setAllowFileAccess(false); // Packaged android_asset resources remain available.
        settings.setDomStorageEnabled(false);
        settings.setDatabaseEnabled(false);
        settings.setGeolocationEnabled(false);
        settings.setCacheMode(WebSettings.LOAD_NO_CACHE);
        settings.setJavaScriptEnabled(true);
        reader.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                return true;
            }
        });
        reader.setOnApplyWindowInsetsListener((view,insets) -> {
            view.setPadding(insets.getSystemWindowInsetLeft(),insets.getSystemWindowInsetTop(),
                    insets.getSystemWindowInsetRight(),insets.getSystemWindowInsetBottom());
            return insets;
        });
        setContentView(reader);
        reader.loadUrl("file:///android_asset/index.html");
    }

    @Override protected void onDestroy() {
        reader.destroy();
        super.onDestroy();
    }
}
