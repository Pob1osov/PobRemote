package cn.crossdesk.mobile;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;
import android.view.Surface;
import java.io.File;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.Arrays;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONObject;

/**
 * PobR 的 CrossDesk/MiniRTC 直连会话。
 *
 * <p>本类刻意保留 cn.crossdesk.mobile.NativeSession 这个类名：CrossDesk 发布的
 * libcrossdesk_android.so 用静态 JNI 符号
 * Java_cn_crossdesk_mobile_NativeSession_* 导出函数，改名会找不到 native 实现。
 * 会话只实现 PobR 主控端需要的能力：Surface 视频、Opus 音频、指针/键盘/文本输入。
 */
final class NativeSession implements AutoCloseable {
    interface Listener {
        void status(String message);
        void connected();
        void ended(String reason);
        void videoSize(int width, int height);
        void data(JSONObject message);
        void clipboard(String text);
        default void stats(int fps, double latencyMs) { }
        default void audioState(boolean enabled) { }
    }

    static {
        System.loadLibrary("crossdesk_android");
    }

    private static final ExecutorService RTC = Executors.newSingleThreadExecutor(r -> {
        Thread thread = new Thread(r, "PobR CrossDesk RTC");
        thread.setDaemon(true);
        return thread;
    });
    private static final String TRUST_KEY = "crossdesk-trust-seed-v1";

    private final Handler main = new Handler(Looper.getMainLooper());
    private final Context context;
    private final Listener listener;
    private final String remote;
    private String password;
    private long handle;
    private volatile boolean connected;
    private volatile boolean closed;
    private Surface surface;
    private AudioPlayer audio;
    private float pointerX = .5f;
    private float pointerY = .5f;
    private boolean muted;
    private long statsWindow = android.os.SystemClock.elapsedRealtime();
    private int framesInWindow;
    private double latencyInWindow;
    private final Runnable timeout = () -> fail("连接超时，请检查直连地址、端口和局域网/IPv6 网络");

    NativeSession(Context context, String remote, String password, Listener listener) {
        this.context = context.getApplicationContext();
        this.remote = remote;
        this.password = password == null ? "" : password;
        this.listener = listener;
    }

    void start() {
        if (closed || handle != 0) return;
        main.postDelayed(timeout, 30000);
        execute(() -> {
            try {
                File logs = new File(context.getNoBackupFilesDir(), "crossdesk");
                if (!logs.isDirectory() && !logs.mkdirs()) {
                    throw new IllegalStateException("无法创建日志目录");
                }
                handle = nCreate(this, "pobr-lan", 52888, "", logs.getAbsolutePath(),
                        "", trustSeed(context), true);
                if (handle == 0) {
                    fail("CrossDesk 原生连接初始化失败（arm64 库不可用或证书初始化失败）");
                    return;
                }
                if (surface != null && surface.isValid()) nSurface(handle, surface);
                if (!nConnect(handle, "", remote, password, "", false)) {
                    fail("无法发起 CrossDesk 直连");
                    return;
                }
                password = "";
            } catch (Throwable error) {
                fail("CrossDesk 连接失败: " + shortMessage(error));
            }
        });
    }

    void surface(Surface value) {
        execute(() -> {
            surface = value;
            if (handle != 0 && !closed) nSurface(handle, value);
        });
    }

    void pointer(float x, float y, int flag, int wheel) {
        pointerX = Math.max(0f, Math.min(1f, x));
        pointerY = Math.max(0f, Math.min(1f, y));
        execute(() -> {
            if (connected && handle != 0) nPointer(handle, pointerX, pointerY, flag, wheel);
        });
    }

    void key(int code, boolean down) {
        execute(() -> {
            if (connected && handle != 0) nKey(handle, code, down);
        });
    }

    void chord(int code, int[] modifiers) {
        if (modifiers == null) modifiers = new int[0];
        final int[] normalized = Arrays.stream(modifiers)
                .filter(value -> value == 16 || value == 17 || value == 18 || value == 91)
                .distinct().toArray();
        execute(() -> {
            if (!connected || handle == 0) return;
            try {
                for (int modifier : normalized) nKey(handle, modifier, true);
                nKey(handle, code, true);
            } finally {
                nKey(handle, code, false);
                for (int i = normalized.length - 1; i >= 0; i--) {
                    nKey(handle, normalized[i], false);
                }
            }
        });
    }

    void text(String value) {
        if (value == null || value.isEmpty()) return;
        final byte[] bytes = value.getBytes(StandardCharsets.UTF_8);
        if (bytes.length > 16 * 1024 || value.indexOf('\0') >= 0) return;
        execute(() -> {
            if (connected && handle != 0) nText(handle, bytes);
        });
    }

    void backspace(int count) {
        if (count <= 0) return;
        execute(() -> {
            if (!connected || handle == 0) return;
            for (int i = 0; i < Math.min(count, 512); i++) {
                nKey(handle, 8, true);
                nKey(handle, 8, false);
            }
        });
    }

    void mute(boolean value) {
        muted = value;
        AudioPlayer player = audio;
        if (player != null) player.setEnabled(!value);
        execute(() -> {
            if (connected && handle != 0) nControl(handle, 2, value ? 0 : 1);
        });
        listener.audioState(!value);
    }

    boolean isMuted() { return muted; }

    @Override
    public void close() {
        if (closed) return;
        closed = true;
        main.removeCallbacks(timeout);
        final AudioPlayer player = audio;
        audio = null;
        if (player != null) player.close();
        RTC.execute(() -> {
            password = "";
            surface = null;
            if (handle != 0) {
                nDestroy(handle);
                handle = 0;
            }
        });
    }

    private void execute(Runnable task) {
        if (closed) return;
        RTC.execute(() -> {
            if (!closed) task.run();
        });
    }

    private void ui(Runnable task) {
        main.post(() -> {
            if (!closed) task.run();
        });
    }

    private void fail(String reason) {
        if (closed) return;
        ui(() -> {
            listener.ended(reason);
            close();
        });
    }

    private static String shortMessage(Throwable error) {
        String value = error.getMessage();
        return value == null || value.isEmpty() ? error.getClass().getSimpleName() : value;
    }

    private static String trustSeed(Context context) {
        SharedPreferences preferences = context.getSharedPreferences("pobr_crossdesk", Context.MODE_PRIVATE);
        String existing = preferences.getString(TRUST_KEY, "");
        if (existing != null && existing.matches("[0-9a-f]{64}")) return existing;
        byte[] seed = new byte[32];
        new SecureRandom().nextBytes(seed);
        StringBuilder text = new StringBuilder(64);
        for (byte value : seed) text.append(String.format("%02x", value & 0xff));
        String generated = text.toString();
        preferences.edit().putString(TRUST_KEY, generated).apply();
        return generated;
    }

    // Native callbacks. Payloads are copied by JNI before these methods run.
    @SuppressWarnings("unused")
    private void onNativeAudio(byte[] pcm) {
        AudioPlayer player = audio;
        if (!closed && player != null) player.offer(pcm);
    }

    @SuppressWarnings("unused")
    private void onNativeVideoFrame(long id, double latency, int width, int height) {
        // Surface 渲染不依赖该回调；用它统计提交帧率和画面延时。
        framesInWindow++;
        if (Double.isFinite(latency) && latency >= 0) latencyInWindow += latency;
        long now = android.os.SystemClock.elapsedRealtime();
        if (now - statsWindow >= 1000) {
            final int fps = Math.round(framesInWindow * 1000f / (now - statsWindow));
            final double average = framesInWindow == 0 ? 0 : latencyInWindow / framesInWindow;
            framesInWindow = 0;
            latencyInWindow = 0;
            statsWindow = now;
            ui(() -> listener.stats(fps, average));
        }
    }

    @SuppressWarnings("unused")
    private void onNativeEvent(int type, byte[] bytes) {
        if (closed) return;
        final String value = new String(bytes, StandardCharsets.UTF_8);
        RTC.execute(() -> {
            if (closed) return;
            try {
                if (type == 2) {
                    JSONObject event = new JSONObject(value);
                    int status = event.optInt("status", -1);
                    String detail = event.optString("detail", "");
                    if (status == 1) {
                        if (connected) return;
                        connected = true;
                        main.removeCallbacks(timeout);
                        nReady(handle, "[]".getBytes(StandardCharsets.UTF_8));
                        AudioPlayer player = new AudioPlayer();
                        audio = player;
                        if (muted) player.setEnabled(false);
                        nControl(handle, 2, muted ? 0 : 1);
                        ui(listener::connected);
                    } else if (status == 0 || status == 2) {
                        ui(() -> listener.status("正在建立 CrossDesk 安全连接…"));
                    } else if (status == 6) {
                        fail("直连密码错误");
                    } else {
                        String reason;
                        switch (status) {
                            case 3: reason = "连接已断开"; break;
                            case 4: reason = detail.isEmpty()
                                    ? "IP 直连失败，请检查电脑的直连地址、端口和网络"
                                    : detail; break;
                            case 5: reason = "远端已关闭连接"; break;
                            case 7: reason = "找不到该设备"; break;
                            case 8: reason = "远端当前不可用"; break;
                            default: reason = detail.isEmpty() ? "直连已结束" : detail;
                        }
                        fail(reason);
                    }
                } else if (type == 4) {
                    JSONObject event = new JSONObject(value);
                    JSONObject info = event.optJSONObject("host_info");
                    if (info != null) {
                        // 能力只用于提示；文本走 nText，旧版 Windows 会自动降级。
                    }
                    ui(() -> listener.data(event));
                } else if (type == 5) {
                    JSONObject event = new JSONObject(value);
                    final int width = event.optInt("width", 0);
                    final int height = event.optInt("height", 0);
                    if (width > 0 && height > 0) ui(() -> listener.videoSize(width, height));
                } else if (type == 6) {
                    ui(() -> listener.clipboard(value));
                } else if (type == 7) {
                    final JSONObject event = new JSONObject(value);
                    ui(() -> listener.data(event));
                }
            } catch (Throwable error) {
                // 协议消息不能把 RTC 线程打崩。
            }
        });
    }

    private static native long nCreate(NativeSession owner, String host, int port,
            String identity, String logs, String certificates, String trustKey,
            boolean controllerOnly);
    private static native boolean nConnect(long handle, String identity, String remote,
            String password, String expectedKey, boolean saved);
    private static native void nReady(long handle, byte[] displayResolutions);
    private static native void nPointer(long handle, float x, float y, int flag, int wheel);
    private static native void nKey(long handle, int code, boolean down);
    private static native void nText(long handle, byte[] text);
    private static native void nControl(long handle, int type, int value);
    private static native void nSurface(long handle, Surface surface);
    private static native void nDestroy(long handle);
}
