# Hinge, multitasking & scene accessories (runtime behavior + APIs)

From the Apple Tech Talk **"Leverage multiple displays and scenes on iPhone Duo"**
(https://developer.apple.com/videos/play/tech-talks/111464/). This is the *behavior /
API* companion to the design HIG in `hig.md` — how the device actually reports the
fold and drives multi-display experiences.

## The hinge

Opening iPhone Duo, **the Home Screen wallpaper reacts to the hinge angle with a zoom
effect** — the continuous fold drives a live visual effect. Your app can do the same.

- **SwiftUI:** `.onHingeChange { previous, current in … }` modifier.
- **UIKit:** `UIHingeInteraction`.

Both expose a discrete **status** — `.closed`, `.partiallyOpen`, `.fullyOpen` — *and*
a **continuous `angle`**. A **null hinge means the device has no hinge** (so the same
code runs fine on non-Duo devices — you just get nil and skip the effect).

```swift
struct InstrumentView: View {
    @State private var pitchBend: Double = 0   // normalized effect value

    var body: some View {
        GuitarView(pitchBend: pitchBend)
            .onHingeChange { _, context in
                // context.hinge is nil on devices without a hinge
                if let hinge = context.hinge, hinge.status == .partiallyOpen {
                    pitchBend = calculatePitchBend(angle: hinge.angle)   // hinge.angle: Angle
                } else {
                    pitchBend = 0                                        // reset when not reading
                }
            }
    }
}
```

**Hinge data is for interactions/effects, NOT layout.** Observe it live to drive
visual effects; for *layout*, use the arrangement and region APIs (`ArrangementView`,
`ReservedRegion` — see `hig.md`). Don't reshape your layout straight from the raw angle.

> **How this maps to the Duo-Blur emulation:** the iPad has no hinge, so the project
> approximates `hinge.angle` with the **gyro** (`MotionManager` → a normalized `fold`
> 0…1) and drives the same wallpaper zoom / blur / scrim. Our `fold` is the stand-in
> for `hinge.angle`; `currentFold()`/`gyroFold()` is the stand-in for `onHingeChange`.
> On real iPhone Duo hardware you'd swap the gyro for `onHingeChange` and read
> `hinge.status`/`hinge.angle` directly — the effect code stays the same shape.

## Split View multitasking & multiple scenes

- **All apps participate in multitasking** — two apps can sit side-by-side, and there's
  a new layout that **stacks video and apps together**; your app handles both the same
  way, using **size classes and scene geometry** for layout decisions. If your app
  already resizes on iPad / iPhone Mirroring, you're most of the way there.
- iPhone Duo is the **first iPhone to support multiple instances (scenes)** of your
  app's UI. If you support this on iPad, it works here too — with one catch:
  **new windows can't be created on the outer display** (that's reserved for the inner
  display). This availability is dynamic, so **handle errors when requesting new scenes**
  and prefer **`UIWindowSceneActivationAction`**, which auto-hides when new windows
  aren't available.

## Scene accessories (content across both displays at once)

Scene accessories let your app show content on **multiple displays simultaneously** —
e.g. iPhone-as-controller for a game on an external display. The system controls their
availability dynamically (enabled by default, can toggle any time); track it with
observation / `onAvailabilityChange`.

**`CameraCaptureAccessory`** (camera apps): pair extra UI on the **outer** display while
the main camera UI stays on the **inner** display — so you can show something to the
person you're photographing/recording. Available when the app is **full-screen on the
inner display with an active camera session**; register it on the same view as the
camera UI.

```swift
struct CameraRootView: View {
    @State private var model = TeleprompterModel()

    var body: some View {
        CameraView(model: model)
            .sceneAccessory {
                CameraCaptureAccessory(isEnabled: $model.isEnabled) {
                    TeleprompterView(model: model)          // shown on the OUTER display
                }
                .onAvailabilityChange { model.isAvailable = $0 }
            }
            .toolbar {
                TeleprompterToggle(isEnabled: $model.isEnabled)
                    .disabled(!model.isAvailable)            // e.g. disabled when closed
            }
    }
}
```

## Related Tech Talks
"Prepare your app for iPhone Duo" · "Strike a pose with adaptive layouts on iPhone Duo"
· "Build a great camera experience for iPhone Duo".
