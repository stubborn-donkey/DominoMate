package com.stubborndonkey.dominomate.login;

import android.app.Activity;
import android.os.CancellationSignal;
import android.util.Log;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

// Godot polls once per frame while the native picker is visible. Never persist or log the ID token.
public final class MateLogin extends GodotPlugin {
    public MateLogin(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "MateLogin"; }
    private CancellationSignal request;
    private String result = "";

    @UsedByGodot public synchronized void cancel() {
        CancellationSignal old = request;
        request = null;
        result = "";
        if (old != null) old.cancel();
    }
    private synchronized void finish(CancellationSignal id, String value) {
        if (id != request) return;
        result = value;
        request = null;
    }
    private void fail(CancellationSignal id, Exception ex) {
        Log.w("MateLogin", ex.getClass().getSimpleName() + ": " + ex.getMessage());
        finish(id, "error");
    }
    @UsedByGodot public synchronized String poll() {
        String value = result;
        result = "";
        return value;
    }
    @UsedByGodot public synchronized void begin(String client) {
        cancel();
        Activity activity = getActivity();
        if (activity == null) { result = "error"; return; }
        CancellationSignal id = new CancellationSignal();
        request = id;
        activity.runOnUiThread(() -> {
            if (id.isCanceled()) return;
            try {
                GetCredentialRequest options = new GetCredentialRequest.Builder()
                    .addCredentialOption(new GetSignInWithGoogleOption.Builder(client).build()).build();
                CredentialManager.create(activity).getCredentialAsync(activity, options, id, activity::runOnUiThread,
                    new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                        public void onResult(GetCredentialResponse response) {
                            try {
                                finish(id, GoogleIdTokenCredential.createFrom(response.getCredential().getData()).getIdToken());
                            } catch (Exception ex) { fail(id, ex); }
                        }
                        public void onError(GetCredentialException ex) {
                            // "[16] Account reauth failed" arrives as a cancellation but means the console setup (SHA-1) is wrong.
                            boolean closed = ex instanceof GetCredentialCancellationException && !String.valueOf(ex.getMessage()).contains("[16]");
                            if (closed) finish(id, "cancel");
                            else fail(id, ex);
                        }
                    });
            } catch (Exception ex) { fail(id, ex); }
        });
    }
}
