// Newly authored. A frame-rate button in the fight's pause menu (compat310.py P_FPS2): a copy of the menu's own QUIT button,
// placed just above it (the whole button instance: background, label and pivot), that cycles 30 / 60 / 120 FPS (Tftf/TftfFrameRate). Compiled into Assembly-CSharp.
using UnityEngine;

public static class TftfFrameRateUi
{
    const string Name = "TftfFrameRateButton";

    public static void Attach(GameObject popup)
    {
        try { AttachInner(popup); }
        catch (System.Exception e) { Debug.LogWarning("[TFTF] frame-rate button: " + e.Message); }
    }

    static void AttachInner(GameObject popup)
    {
        if (popup == null) return;
        Transform container = Find(popup.transform, "QuitButtonContainer");
        if (container == null) return;
        UIButton quit = container.GetComponentInChildren<UIButton>(true);
        if (quit == null) return;
        // The UIButton sits on the instance's Pivot/BG; its label is a sibling, so copy the whole instance
        // (the shared component host's child, two levels under the container).
        Transform source = quit.transform;
        while (source.parent != null && source.parent.parent != container) source = source.parent;
        if (source.parent == null) return;
        Transform parent = source.parent;
        Transform existing = parent.Find(Name);
        if (existing != null) { Refresh(existing.gameObject); return; }

        GameObject copy = Object.Instantiate(source.gameObject, parent, false);
        copy.name = Name;
        float dy = NGUIMath.CalculateRelativeWidgetBounds(source).size.y;
        dy = (dy > 1f ? dy : 88f) + 16f;
        copy.transform.localPosition = source.localPosition + new Vector3(0f, dy, 0f);
        // Widgets anchored outside the button would snap the copy back onto QUIT.
        foreach (UIRect r in copy.GetComponentsInChildren<UIRect>(true))
        {
            Shift(r.bottomAnchor, copy.transform, dy);
            Shift(r.topAnchor, copy.transform, dy);
        }
        // Localization components would put "QUIT" back.
        foreach (MonoBehaviour c in copy.GetComponentsInChildren<MonoBehaviour>(true))
            if (c != null && c.GetType().Name.Contains("Locali")) { c.enabled = false; Object.Destroy(c); }
        UIButton button = copy.GetComponentInChildren<UIButton>(true);
        EventDelegate.Set(button.onClick, () => { TftfFrameRate.Set(TftfFrameRate.Next()); Refresh(copy); });
        Refresh(copy);
    }

    static void Shift(UIRect.AnchorPoint a, Transform root, float dy)
    {
        if (a != null && a.target != null && !a.target.IsChildOf(root)) a.absolute += Mathf.RoundToInt(dy);
    }

    static void Refresh(GameObject button)
    {
        foreach (UILabel label in button.GetComponentsInChildren<UILabel>(true))
        {
            label.overflowMethod = UILabel.Overflow.ShrinkContent;
            label.text = TftfFrameRate.Target + " FPS";
        }
    }

    static Transform Find(Transform t, string name)
    {
        if (t.name == name) return t;
        for (int i = 0; i < t.childCount; i++)
        {
            Transform f = Find(t.GetChild(i), name);
            if (f != null) return f;
        }
        return null;
    }
}
