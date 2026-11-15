import SwiftUI

private struct PlayClock: Animatable {
    var time: Double
    var animatableData: Double {
        get { time }
        set { time = newValue }
    }
}

struct FacePlayView: View {
    var play: FacePlay
    var done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var token = 0

    var body: some View {
        Group {
            if reduce {
                Color.clear
            } else {
                KeyframeAnimator(initialValue: PlayClock(time: 0), trigger: token) { clock in
                    stage(facePose(at: clock.time))
                } keyframes: { _ in
                    KeyframeTrack(\.time) { LinearKeyframe(1, duration: 2.2) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Flare.ground.ignoresSafeArea())
        .onAppear {
            if reduce {
                done()
                return
            }
            token += 1
            Task {
                try? await Task.sleep(for: .seconds(2.35))
                done()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(play.intoJar ? "\(play.name) put money into the jar" : (play.jarCents > 0 ? "\(play.name) took from the jar" : "\(play.name) spent"))
    }

    private func stage(_ pose: FacePose) -> some View {
        ZStack {
            if play.intoJar {
                ScoreJar(fill: min(1, 0.15 + 0.7 * pose.fly), stroke: Flare.paper, gaps: 0, width: 140)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.leading, 36)
                    .padding(.bottom, 120)
                flying(play.jarCents, pose: pose, x: 40, y: -80, intoJar: true)
            } else if play.jarCents > 0 {
                ScoreJar(fill: max(0, 0.72 - 0.4 * pose.fly), stroke: Flare.paper, gaps: 0, width: 140)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.leading, 36)
                    .padding(.bottom, 120)
                flying(play.jarCents, pose: pose, x: -30, y: 90)
            }
            if play.pileCents > 0 {
                flying(play.pileCents, pose: pose, x: -10, y: -30)
            }
            PersonSticker(sticker: play.sticker, name: play.name, size: 132)
                .scaleEffect(pose.headScale)
                .rotationEffect(.degrees(pose.wiggle))
                .offset(y: pose.headY)
                .opacity(pose.headAlpha)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, 64)
                .padding(.trailing, 20)
        }
    }

    private func flying(_ cents: Int, pose: FacePose, x: CGFloat, y: CGFloat, intoJar: Bool = false) -> some View {
        let drift: CGFloat = intoJar ? -110 : 120
        let drop: CGFloat = intoJar ? 260 : -300
        return BillPile(cents: cents)
            .frame(width: 220)
            .offset(x: x + pose.fly * drift, y: y + pose.fly * drop)
            .opacity(pose.billAlpha)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

struct ShoveView: View {
    var shove: ShoveShow
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var token = 0

    var body: some View {
        VStack(spacing: 22) {
            if reduce {
                glass(pose(at: 1))
            } else {
                KeyframeAnimator(initialValue: PlayClock(time: 0), trigger: token) { clock in
                    glass(pose(at: clock.time))
                } keyframes: { _ in
                    KeyframeTrack(\.time) { LinearKeyframe(1, duration: 2.2) }
                }
            }
            if shove.plan.tappable {
                Button(shove.plan.text) { model.yesterdayToken = SheetToken() }
                    .font(Flare.number(22))
                    .foregroundStyle(Flare.flare)
                    .multilineTextAlignment(.center)
                Button("Continue") { model.finishShove() }
                    .foregroundStyle(Flare.paper)
            } else {
                Text(shove.plan.text)
                    .font(Flare.number(22))
                    .foregroundStyle(Flare.flare)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Flare.ground.ignoresSafeArea())
        .onAppear {
            token += 1
            guard !shove.plan.tappable else { return }
            let wait: Double = reduce ? 0.4 : 2.5
            Task {
                try? await Task.sleep(for: .seconds(wait))
                if model.shove?.id == shove.id { model.finishShove() }
            }
        }
    }

    private func pose(at time: Double) -> ShovePose {
        let plan = shove.plan
        return shovePose(at: time, beforeJar: plan.beforeJar, afterJar: plan.afterJar, crackBefore: plan.crackBefore, crackAfter: plan.crackAfter, zoomDown: plan.zoomDown)
    }

    private func jarGaps(_ pose: ShovePose) -> Int {
        if pose.cracks > 1 { return 3 }
        if pose.cracks == 1 { return 1 }
        return pose.fill == 0 ? 1 : 0
    }

    private func glass(_ pose: ShovePose) -> some View {
        VStack(spacing: 18) {
            ScoreJar(fill: pose.fill, stroke: Flare.paper, gaps: jarGaps(pose), width: 180 * pose.scale)
            if pose.upgraded {
                Text("Jar upgraded!")
                    .font(Flare.number(28))
                    .foregroundStyle(Flare.flare)
            } else {
                Text(nextJarLine(cents: Int((pose.fill * Double(pose.goal)).rounded())))
                    .font(.subheadline)
                    .foregroundStyle(Flare.muted)
            }
            Text(jarSizeLine(cents: pose.goal))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Flare.paper)
            if shove.plan.billCents > 0 {
                BillPile(cents: shove.plan.billCents)
                    .scaleEffect(pose.billScale, anchor: .top)
                    .offset(y: pose.billY)
                    .opacity(pose.billAlpha)
            }
        }
    }
}
