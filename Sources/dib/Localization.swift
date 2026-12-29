import Foundation

let isJapanese = Bundle.main.preferredLocalizations.first == "ja"

func text(_ japanese: String, _ english: String) -> String { isJapanese ? japanese : english }

let noMicrophone = text("マイクなし", "No Microphone")
