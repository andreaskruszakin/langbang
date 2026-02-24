import Foundation

@MainActor
protocol GiftCardOfferManaging: AnyObject {
    func onHabitCompleted()
    func trackTrialStatus() async
}
