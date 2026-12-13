package com.mapconductor.flatter.maplibre;

import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import okhttp3.Dispatcher;
import okhttp3.Headers;
import okhttp3.HttpUrl;
import okhttp3.OkHttpClient;
import okhttp3.Request;
import org.maplibre.android.module.http.HttpRequestUtil;

public final class RasterHeaderPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private record Owner(RasterHeaderPlugin engine, int view) {}
    private record Rule(String host, Integer port, Headers headers) {
        boolean matches(HttpUrl url) {
            return host.equalsIgnoreCase(url.host()) && (port == null || port == url.port());
        }
    }

    // MapLibre Native shares one HTTP client across maps and Flutter engines.
    private static final Map<Owner, List<Rule>> owners = new LinkedHashMap<>();
    private static volatile List<Rule> active = Collections.emptyList();
    private static OkHttpClient client;
    private MethodChannel channel;

    private static void publish() {
        List<Rule> snapshot = new ArrayList<>();
        for (List<Rule> rules : owners.values()) snapshot.addAll(rules);
        active = snapshot;
        if (snapshot.isEmpty()) {
            if (client != null) HttpRequestUtil.setOkHttpClient(null);
            client = null;
        } else if (client == null) {
            Dispatcher dispatcher = new Dispatcher();
            dispatcher.setMaxRequestsPerHost(20);
            client = new OkHttpClient.Builder().dispatcher(dispatcher)
                    .addNetworkInterceptor(chain -> {
                        Request request = chain.request();
                        for (Rule rule : active) {
                            if (!rule.matches(request.url())) continue;
                            Request.Builder builder = request.newBuilder();
                            Headers headers = rule.headers();
                            for (int i = 0; i < headers.size(); i++) {
                                builder.header(headers.name(i), headers.value(i));
                            }
                            request = builder.build();
                            break;
                        }
                        return chain.proceed(request);
                    }).build();
            HttpRequestUtil.setOkHttpClient(client);
        }
    }

    @Override
    public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        if (!call.method.equals("replace")) {
            result.notImplemented();
            return;
        }
        try {
            Owner owner = new Owner(this, call.<Integer>argument("owner"));
            List<Map<String, Object>> input = call.argument("rules");
            List<Rule> rules = new ArrayList<>();
            for (Map<String, Object> item : input) {
                Headers.Builder headers = new Headers.Builder();
                Map<?, ?> values = (Map<?, ?>) item.get("headers");
                for (Map.Entry<?, ?> entry : values.entrySet()) {
                    headers.set((String) entry.getKey(), (String) entry.getValue());
                }
                rules.add(new Rule((String) item.get("host"), (Integer) item.get("port"), headers.build()));
            }
            synchronized (owners) {
                if (rules.isEmpty()) owners.remove(owner);
                else owners.put(owner, rules);
                publish();
            }
            result.success(null);
        } catch (IllegalArgumentException e) {
            result.error("INVALID_HEADER", "Invalid raster header name or value", null);
        }
    }

    @Override
    public void onAttachedToEngine(FlutterPluginBinding binding) {
        channel = new MethodChannel(binding.getBinaryMessenger(), "com.mapconductor/maplibre/rasterHeaders");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        synchronized (owners) {
            owners.keySet().removeIf(owner -> owner.engine() == this);
            publish();
        }
    }
}
