// Rebind Ready from C#: typed calls into the kit's GDScript classes.
//
// Optional. A GDScript project never builds this file, and the kit does not need
// it. A C# project (Godot .NET) builds it with its other scripts; delete the
// csharp folder if you would rather call the kit by hand (see "From C#" in the
// guide, README.md). It uses Godot's own C# API and nothing else.
//
// Every call goes through the script's own name, so a name that changes in the
// kit fails a test (tests/test_keybind_csharp.gd), not your build.

using System;
using Godot;
using Godot.Collections;

namespace RebindReady
{
    /// <summary>The pad family a prompt or a button name follows (KeybindActions.PadStyle).</summary>
    public enum PadStyle { Xbox, PlayStation, Switch, SteamDeck, Generic }

    /// <summary>The kind of device used last (KeybindDevices.Kind).</summary>
    public enum DeviceKind { KeyboardMouse, Pad, Touch }

    /// <summary>What a rebind does to a key another action holds (KeybindStore.ConflictRule).</summary>
    public enum ConflictRule { Move, Swap, Refuse, AllowBoth }

    /// <summary>Whose buttons the prompts show: the pad in hand or one family (KeybindSettings.PromptStyle).</summary>
    public enum PromptStyle { Auto, Xbox, PlayStation, Switch, Generic }

    /// <summary>How many settings the Controls screen shows (KeybindTiers.Tier).</summary>
    public enum ControlsTier { Basic, Moderate, Advanced }

    /// <summary>The kit's classes, reached from C#.</summary>
    public static class Rebind
    {
        /// <summary>Where the addon sits. Change it if you moved the folder.</summary>
        public static string Folder = "res://addons/rebind_ready/";

        private static readonly System.Collections.Generic.Dictionary<string, GDScript> Scripts = new();

        private static GDScript Script(string file)
        {
            if (!Scripts.TryGetValue(file, out var script))
            {
                script = GD.Load<GDScript>(Folder + file);
                Scripts[file] = script;
            }
            return script;
        }

        // The classes themselves. Call their static functions with Call("name", ...),
        // and read or set their static variables with Get("name") and Set("name", value).
        public static GDScript Actions => Script("keybind_actions.gd");
        public static GDScript Store => Script("keybind_store.gd");
        public static GDScript Devices => Script("keybind_devices.gd");
        public static GDScript Axes => Script("keybind_axes.gd");
        // Motor assists: Assist.Call("mash_progress", "interact", delta) and the rest of KeybindAssist.
        public static GDScript Assist => Script("keybind_assist.gd");
        // One motor assist choice: Motor.Call("apply", 2) sets Full; Motor.Call("current") reads it back.
        public static GDScript Motor => Script("keybind_motor.gd");
        // Pad layout: Layout.Call("set_swap_triggers", true); Layout.Call("set_stick_swap", 2) swaps while aiming.
        public static GDScript Layout => Script("keybind_layout.gd");
        public static GDScript Players => Script("keybind_players.gd");
        public static GDScript Settings => Script("keybind_settings.gd");
        // The Controls view: Tiers.Call("set_tier", (int)ControlsTier.Advanced), Tiers.Call("shows", "trigger").
        public static GDScript Tiers => Script("keybind_tiers.gd");
        public static GDScript Intents => Script("keybind_intents.gd");
        public static GDScript Touch => Script("keybind_touch.gd");
        public static GDScript Prompt => Script("keybind_prompt.gd");
        public static GDScript RichText => Script("keybind_rich_text.gd");
        public static GDScript ControlsScript => Script("keybind_controls.gd");
        public static GDScript SettingsMenuScript => Script("keybind_settings_menu.gd");
        // "Map my buttons": (Control)WizardScript.New(), then Call("start", current); its signal "finished" carries a bool.
        public static GDScript WizardScript => Script("keybind_wizard.gd");
        // The first-run setup: FirstRunScript.Call("show_once", parent) opens it unless it was shown; Call("open", parent) always.
        public static GDScript FirstRunScript => Script("keybind_first_run.gd");
        // Press modes: PressScript.Call("declare", "use", new Godot.Collections.Array { "tap", "long" }), then each frame PressScript.Call("happened", "use", "long").
        public static GDScript PressScript => Script("keybind_press.gd");
        // Pad models: PadModelsScript.Call("link", guid, "Arcade stick"), then PadModelsScript.Call("watch") once at startup.
        public static GDScript PadModelsScript => Script("keybind_pad_models.gd");
        // Turbo: TurboScript.Call("offer", "fire") at startup, then each frame TurboScript.Call("fired", "fire").
        public static GDScript TurboScript => Script("keybind_turbo.gd");
        // Look feel: LookFeelScript.Set("scoped", aiming), then each frame LookFeelScript.Call("look_from_stick", delta).
        public static GDScript LookFeelScript => Script("keybind_look_feel.gd");

        // Tokens: how the kit writes one binding.
        public static string KeyToken(Key key) => $"key:-:{(long)key}";
        public static string PadToken(JoyButton button) => $"joy:-:{(long)button}";
        public static string MouseToken(MouseButton button) => $"mouse:-:{(long)button}";

        /// <summary>One row of the action table, as KeybindActions.configure takes it.</summary>
        public static Dictionary Row(string name, string group, params string[] defaults)
        {
            var tokens = new Godot.Collections.Array();
            foreach (var token in defaults)
                tokens.Add(token);
            return new Dictionary { { "name", name }, { "group", group }, { "defaults", tokens } };
        }

        /// <summary>KeybindActions.configure: OK, or the table was refused whole.</summary>
        public static Error Configure(Godot.Collections.Array rows) => (Error)Actions.Call("configure", rows).AsInt32();

        /// <summary>KeybindActions.install: makes the actions in the InputMap.</summary>
        public static void Install() => Actions.Call("install");

        /// <summary>
        /// Loads the player's file and applies all of it: bindings, hold or toggle,
        /// invert and speed. Returns the lines to show the player ("" for none).
        /// </summary>
        public static string LoadAndApply(string path = "user://keybinds.cfg")
        {
            var loaded = Store.Call("load", path).AsGodotDictionary();
            Store.Call("apply", loaded["bindings"]);
            Actions.Call("read_toggles", loaded["settings"]);
            Axes.Call("read_settings", loaded["settings"]);
            var lines = new System.Collections.Generic.List<string>();
            foreach (var line in loaded["warnings"].AsGodotArray())
                lines.Add(line.AsString());
            return string.Join("\n", lines);
        }

        /// <summary>KeybindActions.is_active: pressed, or switched on when the player chose Toggle.</summary>
        public static bool IsActive(string action) => Actions.Call("is_active", action).AsBool();

        /// <summary>A combo token: two to four tokens held together, in any order.</summary>
        public static string ComboToken(params string[] parts) => "combo:" + string.Join("&", parts);

        /// <summary>KeybindActions.is_combo: whether a token is a combo.</summary>
        public static bool IsCombo(string token) => Actions.Call("is_combo", token).AsBool();

        /// <summary>KeybindActions.is_held: whether a token, every part of a combo too, is held now.</summary>
        public static bool IsHeld(string token) => Actions.Call("is_held", token).AsBool();

        /// <summary>KeybindActions.label: the words for a token, such as "Space" or "Cross".</summary>
        public static string Label(string token) => Actions.Call("label", token).AsString();

        /// <summary>KeybindActions.pad_style: the names and glyphs pads get.</summary>
        public static PadStyle PadStyle
        {
            get => (PadStyle)Actions.Get("pad_style").AsInt32();
            set => Actions.Set("pad_style", (int)value);
        }

        /// <summary>KeybindStore.conflict_rule: the rule load() reads a file with.</summary>
        public static ConflictRule ConflictRule
        {
            get => (ConflictRule)Store.Get("conflict_rule").AsInt32();
            set => Store.Set("conflict_rule", (int)value);
        }

        /// <summary>KeybindDevices.kind: the device used last.</summary>
        public static DeviceKind DeviceKind => (DeviceKind)Devices.Get("kind").AsInt32();

        /// <summary>KeybindDevices.events().changed: the device in hand changed.</summary>
        public static void OnDeviceChanged(Action<DeviceKind, PadStyle> handler)
        {
            var events = Devices.Call("events").AsGodotObject();
            events.Connect("changed", Callable.From((int kind, int family) => handler((DeviceKind)kind, (PadStyle)family)));
        }

        /// <summary>KeybindAxes.look_from_mouse: mouse motion with the player's invert and speed.</summary>
        public static Vector2 LookFromMouse(Vector2 relative) => Axes.Call("look_from_mouse", relative).AsVector2();

        /// <summary>KeybindAxes.look_from_stick: the look stick with invert, speed and dead zone.</summary>
        public static Vector2 LookFromStick(int device = 0) => Axes.Call("look_from_stick", device).AsVector2();

        /// <summary>Look from four actions, with the look stick's dead zone and the player's invert and speed.</summary>
        public static Vector2 LookFromActions(string left, string right, string up, string down)
            => Axes.Call("look_from_actions", left, right, up, down).AsVector2();

        /// <summary>KeybindSettings.resolution: the window size the player chose (windowed mode only).</summary>
        public static Vector2I Resolution
        {
            get => Settings.Call("resolution").AsVector2I();
            set => Settings.Call("set_resolution", value);
        }

        /// <summary>KeybindSettings.resolutions: the sizes the Video tab offers on this screen.</summary>
        public static Vector2I[] Resolutions()
        {
            var list = new System.Collections.Generic.List<Vector2I>();
            foreach (var size in Settings.Call("resolutions").AsGodotArray())
                list.Add(size.AsVector2I());
            return list.ToArray();
        }

        /// <summary>KeybindSettings.high_contrast: the player asked for high contrast. Your theme reads it.</summary>
        public static bool HighContrast
        {
            get => Settings.Call("high_contrast").AsBool();
            set => Settings.Call("set_high_contrast", value);
        }

        /// <summary>KeybindSettings.subtitles: the player wants subtitles (on until turned off).</summary>
        public static bool Subtitles
        {
            get => Settings.Call("subtitles").AsBool();
            set => Settings.Call("set_subtitles", value);
        }

        /// <summary>KeybindSettings.subtitle_scale: how much larger the player wants them; 1 is your own size.</summary>
        public static float SubtitleScale
        {
            get => Settings.Call("subtitle_scale").AsSingle();
            set => Settings.Call("set_subtitle_scale", value);
        }

        /// <summary>KeybindSettings.subtitle_background: how solid the box behind them is, 0 to 1.</summary>
        public static float SubtitleBackground
        {
            get => Settings.Call("subtitle_background").AsSingle();
            set => Settings.Call("set_subtitle_background", value);
        }

        /// <summary>KeybindSettings.style_subtitle: gives your label the player's three choices.</summary>
        public static void StyleSubtitle(Label label, int baseSize = 24) => Settings.Call("style_subtitle", label, baseSize);

        /// <summary>KeybindSettings.prompt_style: whose buttons the prompts show. Setting it redraws every prompt.</summary>
        public static PromptStyle PromptStyle
        {
            get => (PromptStyle)Settings.Call("prompt_style").AsInt32();
            set => Settings.Call("set_prompt_style", (int)value);
        }

        /// <summary>KeybindSettings.swap_confirm: the pad's right face button confirms and the bottom one goes back (the Nintendo swap).</summary>
        public static bool SwapConfirm
        {
            get => Settings.Call("swap_confirm").AsBool();
            set => Settings.Call("set_swap_confirm", value);
        }

        /// <summary>KeybindSettings.language: the locale the player chose ("" follows the system).</summary>
        public static string Language
        {
            get => Settings.Call("language").AsString();
            set => Settings.Call("set_language", value);
        }

        /// <summary>KeybindSettings.locales: the locales your project's translations cover.</summary>
        public static string[] Locales()
        {
            var list = new System.Collections.Generic.List<string>();
            foreach (var locale in Settings.Call("locales").AsGodotArray())
                list.Add(locale.AsString());
            return list.ToArray();
        }

        /// <summary>A new Controls screen (KeybindControls). Add it to the tree yourself.</summary>
        public static PanelContainer NewControls() => (PanelContainer)ControlsScript.New().AsGodotObject();

        /// <summary>A new Settings menu (KeybindSettingsMenu). Add it to the tree yourself.</summary>
        public static Control NewSettingsMenu() => (Control)SettingsMenuScript.New().AsGodotObject();

        /// <summary>A new button prompt (KeybindPrompt) for one action.</summary>
        public static Control NewPrompt(string action)
        {
            var prompt = (Control)Prompt.New().AsGodotObject();
            prompt.Set("action", action);
            return prompt;
        }
    }
}
