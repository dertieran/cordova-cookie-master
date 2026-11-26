package com.cordova.plugins.cookiemaster;

import org.apache.cordova.CallbackContext;
import org.apache.cordova.CordovaPlugin;
import org.apache.cordova.PluginResult;
import org.json.JSONObject;
import org.json.JSONArray;
import org.json.JSONException;

import android.util.Log;

import java.net.HttpCookie;

import android.webkit.CookieManager;

public class CookieMaster extends CordovaPlugin {

    private final String TAG = "CookieMasterPlugin";
    public static final String ACTION_GET_COOKIE_VALUE = "getCookieValue";
    public static final String ACTION_SET_COOKIE_VALUE = "setCookieValue";
    public static final String ACTION_CLEAR_COOKIES = "clearCookies";
    public static final String ACTION_CLEAR_COOKIE = "clearCookie";

    private String serializeCookie(String cookieName, String cookieValue, JSONObject cookieOptions) throws JSONException {
        HttpCookie cookie = new HttpCookie(cookieName, cookieValue);

        String cookieString = cookie.toString().replace("\"", "");
        if (!cookieOptions.isNull("maxAge")) {
            cookieString += "; Max-Age=" + cookieOptions.getLong("maxAge");
        }
        if (!cookieOptions.isNull("domain")) {
            cookieString += "; Domain=" + cookieOptions.getString("domain");
        }
        if (!cookieOptions.isNull("path")) {
            cookieString += "; Path=" + cookieOptions.getString("path");
        }
        if (cookieOptions.optBoolean("secure", false)) {
            cookieString += "; Secure";
        }
        if (cookieOptions.optBoolean("httpOnly", false)) {
            cookieString += "; HttpOnly";
        }
        if (!cookieOptions.isNull("sameSite")) {
            cookieString += "; SameSite=" + cookieOptions.getString("sameSite");
        }
        return cookieString;
    }

    @Override
    public boolean execute(String action, JSONArray args, final CallbackContext callbackContext) throws JSONException {

        if (ACTION_GET_COOKIE_VALUE.equals(action)) {
            final String url = args.getString(0);
            final String cookieName = args.getString(1);

            cordova.getThreadPool().execute(new Runnable() {
                public void run() {
                    try {
                        CookieManager cookieManager = CookieManager.getInstance();
                        String[] cookies = cookieManager.getCookie(url).split("; ");
                        String cookieValue = "";

                        for (int i = 0; i < cookies.length; i++) {
                            if (cookies[i].contains(cookieName + "=")) {
				cookieValue = cookies[i].substring(cookieName.length() + 1).trim();
                                break;
                            }
                        }

                        JSONObject json = null;
                        if (cookieValue != "") {
                            json = new JSONObject("{cookieValue:\"" + cookieValue + "\"}");
                        }
                        if (json != null) {
                            PluginResult res = new PluginResult(PluginResult.Status.OK, json);
                            callbackContext.sendPluginResult(res);
                        } else {
                            callbackContext.error("Cookie not found!");
                        }
                    } catch (Exception e) {
                        Log.e(TAG, "Exception: " + e.getMessage());
                        callbackContext.error(e.getMessage());
                    }
                }
            });
            return true;

        } else if (ACTION_SET_COOKIE_VALUE.equals(action)) {
            final String url = args.getString(0);
            final String cookieName = args.getString(1);
            final String cookieValue = args.getString(2);
            final JSONObject cookieOptions = args.isNull(3) ? new JSONObject() : args.getJSONObject(3);

            cordova.getThreadPool().execute(new Runnable() {
                public void run() {
                    try {
                        String cookieString = serializeCookie(cookieName, cookieValue, cookieOptions);
                        CookieManager cookieManager = CookieManager.getInstance();
                        cookieManager.setCookie(url, cookieString);
                        cookieManager.flush(); // Sync the cookie to persistent storage.

                        PluginResult res = new PluginResult(PluginResult.Status.OK, "Successfully added cookie");
                        callbackContext.sendPluginResult(res);
                    } catch (Exception e) {
                        Log.e(TAG, "Exception: " + e.getMessage());
                        callbackContext.error(e.getMessage());
                    }
                }
            });
            return true;
        } else if (ACTION_CLEAR_COOKIES.equals(action)) {
            CookieManager.getInstance().removeAllCookie();
            callbackContext.success();
            return true;
        } else if (ACTION_CLEAR_COOKIE.equals(action)) {
            final String url = args.getString(0);
            final String cookieName = args.getString(1);

            cordova.getThreadPool().execute(new Runnable() {
                public void run() {
                    try {
                        HttpCookie cookie = new HttpCookie(cookieName, "InvalidCookie");

                        String cookieString = cookie.toString().replace("\"", "");
                        CookieManager cookieManager = CookieManager.getInstance();
                        cookieManager.setCookie(url, cookieString);
                        cookieManager.flush(); // Sync the invalid cookie to persistent storage in order to overwrite the valid cookie.

                        PluginResult res = new PluginResult(PluginResult.Status.OK, "Successfully cleared cookie");
                        callbackContext.sendPluginResult(res);
                    } catch (Exception e) {
                        Log.e(TAG, "Exception: " + e.getMessage());
                        callbackContext.error(e.getMessage());
                    }
                }
            });
            return true;
        }

        callbackContext.error("Invalid action");
        return false;

    }
}
