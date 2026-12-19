import SwiftUI

/// Home card: today's reading from the active plan and the streak, or an invitation to start one.
struct PlanHomeCard: View {
    @EnvironmentObject private var plans: PlanStore
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        OutlinedCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "calendar").font(.title3)
                    Text("Reading plan").font(.subheadline.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    let streak = plans.streak()
                    if streak > 0 {
                        Label("\(streak)-day streak", systemImage: "flame.fill")
                            .font(.caption.weight(.semibold))
                            .accessibilityIdentifier("plan_streak")
                    }
                }
                if let plan = plans.activePlan {
                    let done = plans.completed(plan).count
                    Text(plan.title).font(.headline)
                    ProgressView(value: Double(done), total: Double(plan.dayCount))
                        .tint(.primary)
                        .accessibilityLabel("\(done) of \(plan.dayCount) days completed")
                    if let day = plans.nextDay(plan) {
                        Text("Day \(day): \(plan.label(day: day, translation: settings.translation))")
                            .font(.subheadline)
                            .accessibilityIdentifier("plan_next_reading")
                        HStack(spacing: 12) {
                            Button {
                                let first = plan.days[day - 1][0]
                                state.open(book: first.book, chapter: first.chapter)
                            } label: {
                                Text("Read").foregroundStyle(Color(.systemBackground))
                            }
                            .buttonStyle(.borderedProminent).tint(.primary)
                            .accessibilityIdentifier("plan_read_today")
                            Button("Mark day \(day) done") { plans.toggle(plan, day: day) }
                                .buttonStyle(.bordered)
                                .accessibilityIdentifier("plan_mark_done")
                            Spacer()
                        }
                    } else {
                        Text("Plan complete. Well done!").font(.subheadline)
                    }
                    NavigationLink("All reading plans") { PlansView() }.font(.subheadline)
                        .accessibilityIdentifier("reading_plans_card")
                } else {
                    Text("Build a daily habit: read the Gospels in 30 days, the Psalms in a month, or the whole Bible in a year.")
                        .font(.subheadline)
                    NavigationLink { PlansView() } label: {
                        Text("Choose a reading plan").foregroundStyle(Color(.systemBackground))
                    }
                    .buttonStyle(.borderedProminent).tint(.primary)
                    .accessibilityIdentifier("reading_plans_card")
                }
            }
        }
    }
}

struct PlansView: View {
    @EnvironmentObject private var plans: PlanStore

    var body: some View {
        List(ReadingPlans.all) { plan in
            NavigationLink { PlanDetailView(plan: plan) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(plan.title).font(.headline)
                        if plans.activePlanId == plan.id {
                            Text("Current").font(.caption2.bold())
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .overlay(Capsule().stroke(Color.primary))
                        }
                    }
                    Text(plan.summary).font(.subheadline).foregroundStyle(.secondary)
                    Text(plans.isStarted(plan)
                         ? "\(plans.completed(plan).count) of \(plan.dayCount) days done"
                         : "\(plan.dayCount) days · \(plan.chapterCount) chapters")
                        .font(.caption)
                }
            }
            .accessibilityIdentifier("plan_\(plan.id)")
        }
        .listStyle(.plain)
        .navigationTitle("Reading plans")
    }
}

struct PlanDetailView: View {
    let plan: ReadingPlan
    @EnvironmentObject private var plans: PlanStore
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        List {
            Section {
                Text(plan.summary)
                let done = plans.completed(plan).count
                ProgressView(value: Double(done), total: Double(plan.dayCount)) {
                    Text("\(done) of \(plan.dayCount) days")
                        .font(.subheadline)
                        .accessibilityIdentifier("plan_progress")
                }
                .tint(.primary)
                if plans.activePlanId == plan.id {
                    Button("Stop this plan", role: .destructive) { plans.stop(plan) }
                        .accessibilityIdentifier("plan_stop")
                } else {
                    Button(plans.isStarted(plan) ? "Make this my current plan" : "Start this plan") { plans.start(plan) }
                        .accessibilityIdentifier("plan_start")
                }
            }
            Section("Daily readings") {
                ForEach(1...plan.dayCount, id: \.self) { day in
                    HStack(alignment: .top, spacing: 12) {
                        Button { plans.toggle(plan, day: day) } label: {
                            Image(systemName: plans.isDone(plan, day: day) ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(.primary)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(plans.isDone(plan, day: day) ? "Day \(day) done" : "Mark day \(day) done")
                        .accessibilityIdentifier("day_\(day)_toggle")
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Day \(day)").font(.subheadline.weight(.semibold))
                            Text(plan.label(day: day, translation: settings.translation)).font(.subheadline)
                            HStack {
                                ForEach(plan.days[day - 1], id: \.self) { ch in
                                    Button("\(ch.chapter)") { state.open(book: ch.book, chapter: ch.chapter) }
                                        .buttonStyle(.bordered)
                                        .font(.caption)
                                        .accessibilityLabel("Read \(settings.translation.bookName(Books.book(ch.book))) \(ch.chapter)")
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle(plan.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
