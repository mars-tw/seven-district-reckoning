package tw.mars.pgs;

import android.app.Activity;
import android.view.View;
import android.widget.Toast;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import java.util.Collections;
import java.util.Set;

/** Called by Godot on its render thread. Keep the SDK and UI on Android's main thread. */
public final class MarsPlayPlugin extends GodotPlugin {
    private static final SignalInfo RESTORE = new SignalInfo("restore_save", String.class);
    private PlayHost host;
    public MarsPlayPlugin(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "MarsPlayPlugin"; }
    @Override public Set<SignalInfo> getPluginSignals() { return Collections.singleton(RESTORE); }
    @Override public View onMainCreate(Activity activity) {
        host = new PlayHost(activity);
        host.start();
        return null;
    }
    @Override public void onMainDestroy() { host = null; }
    @UsedByGodot public void report(int score) {
        runOnUiThread(() -> { if (host != null && score > 0) host.report(score); });
    }
    @UsedByGodot public void menu(String save) {
        runOnUiThread(() -> {
            PlayHost owner = host;
            if (owner != null) owner.menu(save, text -> {
                if (owner == host && text != null) emitSignal(RESTORE, text);
            });
        });
    }
    @UsedByGodot public void notifyResult(String message) {
        runOnUiThread(() -> {
            Activity a = getActivity();
            if (a != null && !a.isFinishing()) Toast.makeText(a, message, Toast.LENGTH_LONG).show();
        });
    }
}
