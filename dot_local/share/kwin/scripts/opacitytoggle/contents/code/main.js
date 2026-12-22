const DIM = 0.75;

function toggle(w) {
    if (w) w.opacity = w.opacity < 1 ? 1 : DIM;
}

function hook(w) {
    w.keepBelowChanged.connect(() => {
        if (!w.keepBelow) return;
        w.keepBelow = false;   // make the button act as a trigger
        toggle(w);
    });
}

workspace.windowList().forEach(hook);
workspace.windowAdded.connect(hook);

registerShortcut("ToggleWindowOpacity", "Toggle Window Opacity", "Meta+O",
                 () => toggle(workspace.activeWindow));
