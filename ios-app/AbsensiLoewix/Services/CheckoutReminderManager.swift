import Foundation
import UserNotifications

@MainActor
final class CheckoutReminderManager: ObservableObject {
    @Published var showCheckoutMascot: Bool = false
    @Published var notificationsAuthorized: Bool = false

    private static let primaryNotifID = "loewix_checkout_reminder_primary"
    private static let backupNotifID = "loewix_checkout_reminder_backup"
    private static let dismissedDateKey = "loewix_chika_checkout_dismissed_ymd"

    func requestNotificationPermissionIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            notificationsAuthorized = granted
        } else {
            notificationsAuthorized = (settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional)
        }
    }

    /// Evaluates today's punch status: schedules local reminders if checked-in without check-out,
    /// cancels reminders once checked out, and shows Chika in-app near/after shift end.
    func syncTodayAttendance(today: TodayAttendance, shift: ShiftInfo) {
        let hasMasuk = today.masuk != nil
        let hasPulang = today.pulang != nil

        guard hasMasuk && !hasPulang else {
            cancelTodayNotifications()
            if hasPulang {
                showCheckoutMascot = false
            }
            return
        }

        // Schedule local iOS notifications for 17:55 WIB and 18:15 WIB (or parsed shift end)
        let (endHour, endMinute) = parseShiftEnd(schedule: shift.schedule)
        scheduleNotifications(endHour: endHour, endMinute: endMinute)

        // Show in-app Chika reminder if it's within 15 mins of shift end (or past it) & not dismissed today
        let wib = TimeZone(identifier: "Asia/Jakarta") ?? .current
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = wib
        let now = Date()
        let nowMinutes = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        let targetMinutes = endHour * 60 + endMinute

        let dismissedYMD = UserDefaults.standard.string(forKey: Self.dismissedDateKey) ?? ""
        if nowMinutes >= (targetMinutes - 15) && dismissedYMD != today.tanggal {
            Haptics.medium()
            showCheckoutMascot = true
        }
    }

    func dismissForToday() {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "Asia/Jakarta")
        UserDefaults.standard.set(f.string(from: Date()), forKey: Self.dismissedDateKey)
        showCheckoutMascot = false
    }

    func cancelTodayNotifications() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [Self.primaryNotifID, Self.backupNotifID]
        )
    }

    private func scheduleNotifications(endHour: Int, endMinute: Int) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.primaryNotifID, Self.backupNotifID])

        let wib = TimeZone(identifier: "Asia/Jakarta") ?? .current
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = wib

        // Primary nudge: 5 minutes before shift end (default 17:55 WIB)
        let primaryTotalMin = max(0, endHour * 60 + endMinute - 5)
        let backupTotalMin = min(23 * 60 + 55, endHour * 60 + endMinute + 15)

        scheduleOne(
            id: Self.primaryNotifID,
            hour: primaryTotalMin / 60,
            minute: primaryTotalMin % 60,
            title: "Chika Retno Sari · Jangan Lupa Absen Pulang!",
            body: "Hayo bestie, sebentar lagi jam pulang nih! Jangan langsung cabut sebelum Absen Pulang di Absensi Loewix ya.",
            calendar: cal,
            timeZone: wib
        )

        scheduleOne(
            id: Self.backupNotifID,
            hour: backupTotalMin / 60,
            minute: backupTotalMin % 60,
            title: "Chika Retno Sari · Udah Absen Pulang Belum?",
            body: "Eits, kelihatannya kamu belum tercatat Absen Pulang hari ini. Yuk absen sekarang biar kehadiranmu lengkap!",
            calendar: cal,
            timeZone: wib
        )
    }

    private func scheduleOne(
        id: String,
        hour: Int,
        minute: Int,
        title: String,
        body: String,
        calendar: Calendar,
        timeZone: TimeZone
    ) {
        let now = Date()
        var comps = calendar.dateComponents([.year, .month, .day], from: now)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        comps.timeZone = timeZone

        guard let fireDate = calendar.date(from: comps), fireDate > now else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func parseShiftEnd(schedule: String) -> (Int, Int) {
        let normalized = schedule.replacingOccurrences(of: ".", with: ":")
        let parts = normalized.components(separatedBy: "-")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count >= 2 {
            let comps = parts[1].split(separator: ":")
            if comps.count >= 2, let h = Int(comps[0]), let m = Int(comps[1]), (0...23).contains(h), (0...59).contains(m) {
                return (h, m)
            }
        }
        return (18, 0)
    }
}
