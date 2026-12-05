package cn.crossdesk.mobile;

import android.content.Context;
import android.graphics.SurfaceTexture;
import android.os.Handler;
import android.os.Looper;
import android.view.Surface;
import androidx.annotation.NonNull;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.view.TextureRegistry;
import org.json.JSONArray;
import org.json.JSONObject;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** Flutter bridge for the CrossDesk MiniRTC LAN/IPv6 direct session. */
public final class PobrCrossDeskBridge implements FlutterPlugin, MethodCallHandler {
    private static final String CHANNEL = "pobr/crossdesk";

    private MethodChannel channel;
    private TextureRegistry textures;
    private Context context;
    private final Handler main = new Handler(Looper.getMainLooper());

    private TextureRegistry.SurfaceTextureEntry textureEntry;
    private Surface textureSurface;
    private NativeSession session;
    private int videoWidth, videoHeight;
    private float pointerX = .5f, pointerY = .5f;
    private boolean muted;

    public static void registerWith(FlutterEngine engine) {
        engine.getPlugins().add(new PobrCrossDeskBridge());
    }

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        context = binding.getApplicationContext();
        textures = binding.getTextureRegistry();
        channel = new MethodChannel(binding.getBinaryMessenger(), CHANNEL);
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        if (channel != null) channel.setMethodCallHandler(null);
        disposeSession();
        channel = null;
        textures = null;
        context = null;
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        try {
            switch (call.method) {
                case "connect": {
                    String endpoint = call.argument("endpoint");
                    String password = call.argument("password");
                    boolean audioEnabled = !Boolean.FALSE.equals(call.argument("audio"));
                    if (endpoint == null || endpoint.trim().isEmpty()) {
                        result.error("bad_endpoint", "直连地址为空", null);
                        return;
                    }
                    if (password == null || !password.matches("[A-Za-z0-9]{6}")) {
                        result.error("bad_password", "直连密码必须是 6 位字母或数字", null);
                        return;
                    }
                    disposeSession();
                    long textureId = openSession(endpoint.trim(), password, audioEnabled);
                    result.success(textureId);
                    return;
                }
                case "disconnect":
                    disposeSession();
                    result.success(null);
                    return;
                case "pointer": {
                    Float x = number(call.argument("x"), .5f);
                    Float y = number(call.argument("y"), .5f);
                    Integer flag = call.argument("flag");
                    Integer wheel = call.argument("wheel");
                    pointerX = clamp(x);
                    pointerY = clamp(y);
                    if (session != null) session.pointer(pointerX, pointerY,
                            flag == null ? 0 : flag, wheel == null ? 0 : wheel);
                    result.success(null);
                    return;
                }
                case "button": {
                    Integer button = call.argument("button");
                    Boolean pressed = call.argument("pressed");
                    if (session == null || button == null || pressed == null) {
                        result.success(null);
                        return;
                    }
                    int flag = 0;
                    if (button == 1) flag = pressed ? 1 : 2;
                    else if (button == 3) flag = pressed ? 3 : 4;
                    else flag = pressed ? 5 : 6;
                    session.pointer(pointerX, pointerY, flag, 0);
                    result.success(null);
                    return;
                }
                case "scroll": {
                    Integer direction = call.argument("direction");
                    if (session != null && direction != null && direction != 0) {
                        session.pointer(pointerX, pointerY, 7, direction > 0 ? 1 : -1);
                    }
                    result.success(null);
                    return;
                }
                case "key": {
                    Integer code = call.argument("code");
                    Boolean down = call.argument("down");
                    if (session != null && code != null && down != null) session.key(code, down);
                    result.success(null);
                    return;
                }
                case "chord": {
                    Integer code = call.argument("code");
                    List<Integer> bits = call.argument("modifiers");
                    if (session != null && code != null) {
                        List<Integer> keys = new ArrayList<>();
                        int mask = 0;
                        if (bits != null) for (Integer bit : bits) if (bit != null) mask |= bit;
                        if ((mask & 1) != 0) keys.add(16);
                        if ((mask & 2) != 0) keys.add(17);
                        if ((mask & 4) != 0) keys.add(18);
                        if ((mask & 8) != 0) keys.add(91);
                        int[] values = new int[keys.size()];
                        for (int i = 0; i < values.length; i++) values[i] = keys.get(i);
                        session.chord(code, values);
                    }
                    result.success(null);
                    return;
                }
                case "text": {
                    String text = call.argument("text");
                    Integer deletions = call.argument("deletions");
                    if (session != null) {
                        if (deletions != null && deletions > 0) session.backspace(deletions);
                        if (text != null && !text.isEmpty()) session.text(text);
                    }
                    result.success(null);
                    return;
                }
                case "clipboard": {
                    String text = call.argument("text");
                    if (session != null && text != null) session.text(text);
                    result.success(null);
                    return;
                }
                case "mute": {
                    Boolean value = call.argument("value");
                    muted = Boolean.TRUE.equals(value);
                    if (session != null) session.mute(muted);
                    result.success(null);
                    return;
                }
                case "videoSize":
                    result.success(new int[]{videoWidth, videoHeight});
                    return;
                default:
                    result.notImplemented();
            }
        } catch (Throwable error) {
            result.error("crossdesk_error", error.getMessage(), null);
        }
    }

    private long openSession(String endpoint, String password, boolean audioEnabled) {
        textureEntry = textures.createSurfaceTexture();
        final TextureRegistry.SurfaceTextureEntry entry = textureEntry;
        SurfaceTexture texture = entry.surfaceTexture();
        texture.setDefaultBufferSize(1920, 1080);
        // Flutter 的 TextureRegistry 自己消费 SurfaceTexture 的帧；不要覆盖
        // onFrameAvailableListener，否则纹理不会刷新。
        textureSurface = new Surface(texture);
        final long textureId = entry.id();
        session = new NativeSession(context, endpoint, password, new NativeSession.Listener() {
            @Override public void status(String message) {
                sendEvent("status", message, 0, 0);
            }
            @Override public void connected() {
                if (session != null) session.mute(muted);
                sendEvent("connected", "", 0, 0);
            }
            @Override public void ended(String reason) {
                sendEvent("ended", reason, 0, 0);
                main.post(() -> {
                    if (entry == textureEntry) disposeSession();
                });
            }
            @Override public void videoSize(int width, int height) {
                videoWidth = width;
                videoHeight = height;
                if (videoWidth > 0 && videoHeight > 0) {
                    texture.setDefaultBufferSize(videoWidth, videoHeight);
                }
                sendEvent("videoSize", "", width, height);
            }
            @Override public void data(JSONObject message) {
                Map<String, Object> payload = jsonMap(message);
                if (channel == null) return;
                Map<String, Object> event = new HashMap<>();
                event.put("type", "data");
                event.put("data", payload);
                main.post(() -> {
                    if (channel != null) channel.invokeMethod("event", event);
                });
            }
            @Override public void clipboard(String text) {
                sendEvent("clipboard", text, 0, 0);
            }
            @Override public void stats(int fps, double latencyMs) {
                if (channel == null) return;
                Map<String, Object> event = new HashMap<>();
                event.put("type", "stats");
                event.put("fps", fps);
                event.put("latencyMs", latencyMs);
                main.post(() -> {
                    if (channel != null) channel.invokeMethod("event", event);
                });
            }
            @Override public void audioState(boolean enabled) {
                sendEvent("audio", enabled ? "on" : "off", 0, 0);
            }
        });
        if (!audioEnabled) session.mute(true);
        session.surface(textureSurface);
        session.start();
        return textureId;
    }

    private void disposeSession() {
        if (session != null) {
            session.close();
            session = null;
        }
        if (textureSurface != null) {
            textureSurface.release();
            textureSurface = null;
        }
        if (textureEntry != null) {
            textureEntry.release();
            textureEntry = null;
        }
        videoWidth = videoHeight = 0;
    }

    private void sendEvent(String type, String message, int width, int height) {
        if (channel == null) return;
        Map<String, Object> event = new HashMap<>();
        event.put("type", type);
        if (message != null && !message.isEmpty()) event.put("message", message);
        if (width > 0 && height > 0) {
            event.put("width", width);
            event.put("height", height);
        }
        main.post(() -> {
            if (channel != null) channel.invokeMethod("event", event);
        });
    }

    private static float clamp(float value) {
        return Math.max(0f, Math.min(1f, value));
    }

    private static Float number(Object value, float fallback) {
        return value instanceof Number ? ((Number) value).floatValue() : fallback;
    }

    private static Map<String, Object> jsonMap(JSONObject object) {
        Map<String, Object> result = new HashMap<>();
        java.util.Iterator<String> iterator = object.keys();
        while (iterator.hasNext()) {
            String key = iterator.next();
            Object value = object.opt(key);
            if (value instanceof JSONObject) value = jsonMap((JSONObject) value);
            else if (value instanceof JSONArray) value = jsonList((JSONArray) value);
            result.put(key, value);
        }
        return result;
    }

    private static List<Object> jsonList(JSONArray array) {
        List<Object> result = new ArrayList<>();
        for (int i = 0; i < array.length(); i++) {
            Object value = array.opt(i);
            if (value instanceof JSONObject) value = jsonMap((JSONObject) value);
            else if (value instanceof JSONArray) value = jsonList((JSONArray) value);
            result.add(value);
        }
        return result;
    }
}
