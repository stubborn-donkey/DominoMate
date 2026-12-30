package com.stubborndonkey.dominomate;

import android.app.Activity;
import android.os.CancellationSignal;
import androidx.core.content.ContextCompat;
import androidx.credentials.ClearCredentialStateRequest;
import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.ClearCredentialException;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;
import org.json.JSONObject;

/**
 * 안드로이드의 구글 계정 고르기 창을 띄우는 작은 부품. account.gd 가 부름.
 * 결과는 웹과 같은 방식으로, 글자 하나(out)에 담아 두면 게임이 take()로 가져감:
 *   {"id_token": "..."}            성공
 *   {"error": "...", "closed": b}  실패. closed = 사용자가 창을 닫음
 */
public final class GoogleLogin {
	private static String out = "";
	private static int turn = 0;                 // 취소한 창의 늦은 결과를 버리려고 셈
	private static CancellationSignal signal;

	private GoogleLogin() {}

	public static void start(Activity activity, String webClientId) {
		final int mine;
		final CancellationSignal stop = new CancellationSignal();
		synchronized (GoogleLogin.class) {
			mine = ++turn;
			out = "";
			signal = stop;
		}
		activity.runOnUiThread(() -> {
			try {
				GetCredentialRequest request = new GetCredentialRequest.Builder()
					.addCredentialOption(new GetSignInWithGoogleOption.Builder(webClientId).build())
					.build();
				CredentialManager.create(activity).getCredentialAsync(activity, request, stop, ContextCompat.getMainExecutor(activity),
					new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
						@Override public void onResult(GetCredentialResponse result) {
							try {
								Credential c = result.getCredential();
								if (!(c instanceof CustomCredential) || !GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(c.getType()))
									throw new IllegalStateException("unexpected credential " + c.getType());
								finish(mine, new JSONObject().put("id_token", GoogleIdTokenCredential.createFrom(c.getData()).getIdToken()));
							} catch (Exception e) { fail(mine, e); }
						}
						@Override public void onError(GetCredentialException e) { fail(mine, e); }
					});
			} catch (Exception e) { fail(mine, e); }
		});
	}

	public static synchronized String take() {
		String got = out;
		out = "";
		return got;
	}

	public static synchronized void cancel() {
		turn++;
		out = "";
		if (signal != null) signal.cancel();
		signal = null;
	}

	/** 로그아웃: 다음에 다시 계정을 고르게 함 */
	public static void forget(Activity activity) {
		activity.runOnUiThread(() -> {
			try {
				CredentialManager.create(activity).clearCredentialStateAsync(new ClearCredentialStateRequest(), null, ContextCompat.getMainExecutor(activity),
					new CredentialManagerCallback<Void, ClearCredentialException>() {
						@Override public void onResult(Void nothing) {}
						@Override public void onError(ClearCredentialException e) {}
					});
			} catch (Exception e) { android.util.Log.w("GoogleLogin", e); }
		});
	}

	private static synchronized void finish(int whose, JSONObject got) {
		if (whose != turn) return;
		out = got.toString();
		signal = null;
	}

	private static void fail(int whose, Exception e) {
		android.util.Log.w("GoogleLogin", e);
		String why = e.getClass().getSimpleName() + ": " + e.getMessage();
		// "[16] Account reauth failed" 는 취소처럼 오지만 콘솔 설정(SHA-1)이 틀렸을 때 나는 오류
		boolean closed = e instanceof GetCredentialCancellationException && !why.contains("[16]");
		try { finish(whose, new JSONObject().put("error", why).put("closed", closed)); } catch (org.json.JSONException impossible) { }
	}
}
