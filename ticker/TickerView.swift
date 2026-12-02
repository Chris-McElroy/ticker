//
//  TickerView.swift
//  ticker
//
//  Created by Chris McElroy on 11/10/22.
//

import SwiftUI
import Combine
import ScriptingBridge
import Cocoa

var showSeconds: Bool = Storage.bool(.showSeconds)
var showDays: Bool = Storage.bool(.showDays)
var showTotals: Bool = false
//var checkinThreshold: Double = 2520
var lastAc = 0
var warning = false
let shortcutsShellURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
let calendarPath = URL(fileURLWithPath: "/Users/chris/Library/Mobile Documents/iCloud~is~workflow~my~workflows/Documents/slots/calendar.txt")

// Load framework
let bundle = CFBundleCreate(kCFAllocatorDefault, NSURL(fileURLWithPath: "/System/Library/PrivateFrameworks/MediaRemote.framework"))

struct TickerView: View {
    @ObservedObject var storage = Storage.main
    @State var tickerHistory: [[Ticker]] = [Storage.tickerArray().compactMap { Ticker(from: $0) }]
	@State var versionsBack: Int = 0
	@State var selectedTicker: Int = Storage.int(.selected)
	@State var isActive: Bool = false
	@State var updater: Bool = false
	@State var blockTime: Date? = nil
	@State var hiding: Bool = false
	@State var flashing: Bool = false
    @State var tabDown: String? = nil
//	@State var nextCheckin: Date? = nil
	@State var activeCountdowns = 2
//	@State var remainingPower: Int = getRemainingPower()
//    @State var consumeWarning: Date? = nil
    @State var fileCheckCount: Int = 0
    @State var currentSlot: Slot = .none
    
    @State var screenResChanged = NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
    let youtubeID = "com.apple.Safari.WebApp.D380587C-9309-4FB3-B3ED-3CD539EFA20B"
	
    var tickers: [Ticker] {
        return tickerHistory[tickerHistory.count - 1 - versionsBack]
//        if let consumeTicker = CooldownTimer.consume {
//            temp += [consumeTicker]
//        }
//        if let projectTicker = CooldownTimer.project {
//            temp += [projectTicker]
//        }
//        return temp
    }
	var currentTicker: Ticker? { tickers.isEmpty ? nil : tickers[selectedTicker] }
	
    var body: some View {
		HStack {
			Spacer()
			VStack(spacing: 0) {
				Spacer()
				VStack(alignment: .trailing, spacing: 0) {
					ForEach(0..<Int(tickers.count), id: \.self) { i in
						Text(tickers[i].getString())
							.underline(isActive && i == selectedTicker)
							.italic(!tickers[i].active)
							.opacity(tickers[i].visible ? 1 : (isActive ? 0.3 : 0))
                            .foregroundStyle(.white) // (tickers[i] as? CooldownTimer)?.color ?? .white
							.background(tickers[i].visible || isActive ? .black.opacity(0.5) : .clear)
                            .frame(height: !tickers[i].visible && !isActive ? 0 : nil)
					}
					let time = getCurrentTime(withDay: showDays || isActive)
					if !showDays && isActive {
						HStack(spacing: 0) {
							Text(time.day).opacity(0.3)
							Text(time.time)
						}
						.background(.black.opacity(0.6))
						.bold(true)
                        .foregroundStyle(currentSlot.color())
                    } else {
                        Text((showDays ? time.day : "") + time.time)
							.italic(isActive)
							.background(.black.opacity(0.6))
                            .foregroundStyle(currentSlot.color())
					}
					Spacer().frame(height: (updater ? 2 : 2))
				}
				.fixedSize()
			}
		}
		.foregroundColor(.white)
//		.foregroundColor(Color(hue: 0, saturation: 0, brightness: 0.5)) // for vera's gray
		.frame(width: 500, height: 500)
//        .onChange(of: CooldownTimer.projectState, {
//            selectedTicker = min(max(selectedTicker, 0), tickers.count - 1)
//            Storage.set(selectedTicker, for: .selected)
//        })
//        .onChange(of: CooldownTimer.consumeState, {
//            selectedTicker = min(max(selectedTicker, 0), tickers.count - 1)
//            Storage.set(selectedTicker, for: .selected)
//        })
		.onReceive(NotificationCenter.default.publisher( for: NSApplication.didBecomeActiveNotification)) { _ in
			isActive = true
//			nextCheckin = nil
//			for ticker in tickers {
//				ticker.flashing = false
//			}
//			if tickers.isEmpty {
//				setTickers([Ticker()])
//				selectedTicker = 0
//				Storage.set(selectedTicker, for: .selected)
//			}
		}
		.onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
			isActive = false
			showTotals = false
//			setCheckin()
			
			let topVisible = tickers.firstIndex(where: { $0.visible }) ?? tickers.count
			let bottomInvisible = tickers.lastIndex(where: { !$0.visible }) ?? 0
			guard tickers.contains(where: { $0.offsetChange != nil }) || topVisible < bottomInvisible else { return }
			let lastCurrentTicker = currentTicker
			var newTickers = tickers
			for (i, ticker) in newTickers.enumerated() {
				newTickers[i] = ticker.offsetResolved()
			}
			setTickers(newTickers.filter({ !$0.visible }) + newTickers.filter({ $0.visible }))
			selectedTicker = tickers.firstIndex(where: { $0 === lastCurrentTicker }) ?? selectedTicker
			Storage.set(selectedTicker, for: .selected)
		}
        .background(KeyPressHelper(keyDownFunc, keyUpFunc))
		.onAppear {
            selectedTicker = min(max(selectedTicker, 0), tickers.count - 1)
            Storage.set(selectedTicker, for: .selected)
			Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true, block: { _ in
                monitorTickers()
				updater.toggle()
			})
//			Timer.scheduledTimer(withTimeInterval: 100, repeats: true, block: { _ in
//				remainingPower = getRemainingPower()
//			})
		}
//		.onAppear {
//			wakeFromSleepFunc = {
//				if let (i, walkTicker) = tickers.enumerated().first(where: { $0.element.name.contains("walk") }) {
//					selectedTicker = i
//					let newTicker = walkTicker
//                    guard let start = newTicker.start else { return }
//                    var time = Date().timeIntervalSince(start) + newTicker.offset
//                    if time >= 0 { time += 900 }
//                    let change = Int(time/900)*15
//                    newTicker.offsetType = .neg
//                    newTicker.equivalentOffset = false
//                    newTicker.offsetChange = showSeconds ? "\(change).0" : "\(change)"
//                    setCurrentTicker(newTicker.offsetResolved())
//				}
//			}
//		}
        .onReceive(screenResChanged, perform: { _ in
            redrawWindows()
//                    WindowHelper.refreshScripts()
        })
//        .onAppear {
//            projectKey.keyDownHandler = {
//                NSApplication.shared.activate(ignoringOtherApps: true)
//                guard CooldownTimer.projectState == .none && CooldownTimer.project == nil else {
//                    selectedTicker = tickers.count - 1
//                    Storage.set(selectedTicker, for: .selected)
//                    return
//                }
//                setTickers(tickers + [CooldownTimer(name: "", origin: .now, start: nil, offset: 0, visible: true, project: true, cooldown: false)])
//                selectedTicker = tickers.count - 1
//                Storage.set(selectedTicker, for: .selected)
//            }
//            consumeKey.keyDownHandler = {
//                NSApplication.shared.activate(ignoringOtherApps: true)
//                guard CooldownTimer.consumeState == .none && CooldownTimer.consume == nil else {
//                    selectedTicker = tickers.count - (CooldownTimer.project == nil ? 1 : 2)
//                    Storage.set(selectedTicker, for: .selected)
//                    return
//                }
//                setTickers(tickers + [CooldownTimer(name: "", origin: .now, start: nil, offset: 0, visible: true, project: false, cooldown: false)])
//                selectedTicker = tickers.count - (CooldownTimer.project == nil ? 1 : 2)
//                Storage.set(selectedTicker, for: .selected)
//            }
//        }
        .onAppear(perform: redrawWindows)
        .font(Font.custom("Baskerville", size: 14.0))
	}
	
	func setTickers(_ newTickers: [Ticker]) {
		if versionsBack != 0 {
			tickerHistory.removeLast(versionsBack)
			versionsBack = 0
		}
//        CooldownTimer.project = newTickers.compactMap({ $0 as? CooldownTimer }).first(where: { $0.project })
//        CooldownTimer.consume = newTickers.compactMap({ $0 as? CooldownTimer }).first(where: { !$0.project })
//        let filteredTickers = newTickers.filter { $0 as? CooldownTimer == nil }
        tickerHistory.append(newTickers)
		storeTickers()
	}
	
	func setCurrentTicker(_ newValue: Ticker?) {
		guard let newValue else { return }
		if tickers.isEmpty { return }
//        if let cooldownTicker = newValue as? CooldownTimer {
//            if cooldownTicker.project {
//                CooldownTimer.project = cooldownTicker
//            } else {
//                CooldownTimer.consume = cooldownTicker
//            }
//        } else {
        var newTickers = tickers
        newTickers[selectedTicker] = newValue
        setTickers(newTickers)
//        }
	}
    
//    func appleEvent(keyword: StaticString) -> AEKeyword {
//        keyword
//            .utf8Start
//            .withMemoryRebound(to: DescType.self, capacity: 1, \.pointee)
//            .bigEndian
//    }
	
	func monitorTickers() {
        fileCheckCount += 1
        if fileCheckCount > 5 {
            fileCheckCount = 0
            if let newSlotString = try? String(contentsOf: calendarPath), let newSlot = Slot(rawValue: newSlotString) {
                currentSlot = newSlot
            }
        }
        
//        for cooldownTicker in [CooldownTimer.project, CooldownTimer.consume].compactMap({ $0 }) {
//            _ = cooldownTicker.getTimeString()
//            if !cooldownTicker.wasNegative {
//                if let (i, _) = tickers.enumerated().first(where: { $0.element === cooldownTicker }) {
//                    var newTickers = tickers
//                    newTickers.remove(at: i)
//                    selectedTicker = min(max(selectedTicker, 0), newTickers.count - 1)
//                    setTickers(newTickers)
//                    Storage.set(selectedTicker, for: .selected)
//                }
//                cooldownTicker.state = .none
//                Storage.set(cooldownTicker.state.rawValue, for: cooldownTicker.project ? .projectTimerState : .consumeTimerState)
//            } else if cooldownTicker.active { // TODO this is what i need to edit
//                if cooldownTicker.nearlyFlashing && cooldownTicker.start != consumeWarning {
//                    consumeWarning = cooldownTicker.start
//                    if NSWorkspace.shared.frontmostApplication?.id == youtubeID {
//                        if let youtube = NSWorkspace.shared.frontmostApplication, youtube.id == youtubeID {
//                            let src = CGEventSource(stateID: .hidSystemState)
//                            CGEvent(keyboardEventSource: src, virtualKey: 53, keyDown: true)?.post(tap: .cghidEventTap)
//                            CGEvent(keyboardEventSource: src, virtualKey: 53, keyDown: false)?.post(tap: .cghidEventTap)
//                        }
//                    }
//                } else if cooldownTicker.flashing && cooldownTicker.start == consumeWarning { // TODO move this up to the negative bit cuz it doesn't flash anymore, and make it more general than just youtube
//                    consumeWarning = nil
//                    if let youtube = NSWorkspace.shared.frontmostApplication, youtube.id == youtubeID {
//                        youtube.hide()
//                        try! Process.run(shortcutsShellURL, arguments: ["run", "pause"], terminationHandler: nil)
//                    }
//                }
//            }
//            
//        }
		let hidingTicker = tickers.enumerated().first(where: { $0.element.flashing && !$0.element.name.contains(".") })
//		let flashingTicker = tickers.enumerated().first(where: { $0.element.flashing && $0.element.name.contains("\\") })
        warning = tickers.contains(where: { $0.nearlyFlashing && !$0.name.contains(".") })
        AppTimers.updateAppTimers(with: tickers)
        
//        if consumeWarning == nil {
//            if let ticker = tickers.first(where: { $0.nearlyFlashing }) {
//                consumeWarning = ticker.start
//                if NSWorkspace.shared.runningApplications.contains(where: { $0.id == youtubeID }) {
//                    Timer.scheduledTimer(withTimeInterval: 13, repeats: false, block: { _ in
//                        try! Process.run(shortcutsShellURL, arguments: ["run", "pause"], terminationHandler: nil)
//                    })
//                }
//                if NSWorkspace.shared.frontmostApplication?.id == youtubeID {
//                    if let youtube = NSWorkspace.shared.frontmostApplication, youtube.id == youtubeID {
//                        let src = CGEventSource(stateID: .hidSystemState)
//                        CGEvent(keyboardEventSource: src, virtualKey: 53, keyDown: true)?.post(tap: .cghidEventTap)
//                        CGEvent(keyboardEventSource: src, virtualKey: 53, keyDown: false)?.post(tap: .cghidEventTap)
//                    }
//                }
//            }
//        }
		
		if let hidingTicker {
//            consumeWarning = nil
			if !hiding {
				if !isActive {
					selectedTicker = hidingTicker.offset
					blockTime = .now.advanced(by: 1)
//					let executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
//					try! Process.run(executableURL, arguments: ["run", "pause"], terminationHandler: nil)
				}
				hiding = true
			}
			if !isActive {
				NSApplication.shared.activate(ignoringOtherApps: true)
			}
			if !hideWindow.isVisible { hideWindow.setIsVisible(true) }
			hideWindow.orderFront(nil)
		} else {
			hiding = false
			hideWindow.close()
		}
		
//		if let flashingTicker {
//            consumeWarning = nil
//			if !flashing {
//				if hiding {
//					flashing = true
//					return
//				}
//				if !isActive {
//					selectedTicker = flashingTicker.offset
//					blockTime = .now.advanced(by: 1)
//					NSApplication.shared.activate(ignoringOtherApps: true)
//				}
//				flashing = true
//			}
//		} else {
//			flashing = false
//		}
        
        handleWarningUpdate()
		
//		if let nextCheckin, nextCheckin <= .now {
//			// assumed to not be active bc it's reset when it's active
//			self.nextCheckin = nil
//			activeCountdowns = tickers.reduce(0, { $0 + ($1.validCountdown ? 1 : 0) })
//			if activeCountdowns < 1 || flashing {
//				if let flashingTicker {
//					selectedTicker = flashingTicker.offset
//				}
//				blockTime = .now.advanced(by: 1)
//				NSApplication.shared.activate(ignoringOtherApps: true)
//			}
//		}
	}
	
//	func setCheckin() {
//		if flashing {
//			nextCheckin = .now.advanced(by: 60)
//			return
//		}
//		
//		checkinThreshold = abs(tickers.first(where: { $0.name == "checkin" })?.offset ?? 2520)
//		if checkinThreshold < 60 { return }
//		tickers.forEach { _ = $0.getTimeString() }
//		activeCountdowns = tickers.reduce(0, { $0 + ($1.validCountdown ? 1 : 0) })
//		if activeCountdowns < 1 {
//			nextCheckin = .now.advanced(by: 300)
//		}
//	}
	
//	func getTimeView() -> some View {
//		let time = getCurrentTime().split(separator: ".")
//		let power = remainingPower
//		let color: Color
//
//		switch power {
//		case 80...100: color = Color(.displayP3, red: 0, green: 0.85, blue: 0.3)
//		case 50..<80: color = .white
//		case 20..<50: color =  Color(.displayP3, red: 0.88, green: 0.62, blue: 0.0, opacity: 1.0)
//		default: color = Color(.displayP3, red: 1, green: 0.0, blue: 0.0, opacity: 1.0)
//		}
//
//		return Text(time[0]) + Text(".").foregroundColor(color) + Text(time[1])
//	}
	
	func keyDownFunc(event: NSEvent) {
		if event.keyCode == 53 { // esc
			if currentTicker?.offsetChange != nil {
                currentTicker?.resetOffset(eq: false)
			} else {
				NSApplication.shared.hide(nil)
				NSApplication.shared.unhideWithoutActivation()
			}
			
			updater.toggle()
		}
		
        if event.specialKey == .tab {
            if tabDown == nil { tabDown = "" }
        } else if let tabDown, event.characters != "" {
            self.tabDown = tabDown + (event.characters ?? "")
            return
        }
        
        if event.modifierFlags.contains(.command) {
            if event.characters == "s" { // vera may want to change this back to space, along with other changes
//                print(tickers.count(where: { $0 as? CooldownTimer != nil }), tickerHistory.count, tickerHistory.last?.count(where: { $0 as? CooldownTimer != nil }))
                if let currentTicker {
                    setCurrentTicker(currentTicker.activityToggled())
                }
            } else if event.characters == "h" {
                NSApplication.shared.hide(nil)
                NSApplication.shared.unhideWithoutActivation()
            } else if event.characters == "o" {
                setTickers([Ticker()] + tickers)
				selectedTicker = 0
				Storage.set(selectedTicker, for: .selected)
			} else if event.characters == "m" {
				if let currentTicker {
					currentTicker.visible.toggle()
				}
			} else if event.characters == "g" {
				if let currentTicker {
					setCurrentTicker(currentTicker.offsetResolved())
				}
			} else if event.characters == "z" {
				if event.modifierFlags.contains(.shift) {
					versionsBack = max(versionsBack - 1, 0)
				} else {
					versionsBack = min(versionsBack + 1, tickerHistory.count - 1)
				}
                selectedTicker = min(max(selectedTicker, 0), tickers.count - 1)
//			} else if event.characters == "œ" {
//				NSApp.terminate(self)
			} else if event.characters == "c" {
				guard let copyString = currentTicker?.getTimeString(copy: true) else { return }
				NSPasteboard.general.declareTypes([.string], owner: nil)
				NSPasteboard.general.setString(copyString, forType: .string)
			} else if event.characters == "a" {
				showTotals.toggle()
			} else if event.characters == "i" { // make this d for vera
				showDays.toggle()
				Storage.set(showDays, for: .showDays)
			} else if event.characters == "t" {
				showSeconds.toggle()
				Storage.set(showSeconds, for: .showSeconds)
			} else if event.characters == "w" {
				if tickers.count > 0 {
                    selectedTicker = min(max(selectedTicker, 0), tickers.count - 1)
					var newTickers = tickers
//                    if let cooldownTicker = currentTicker as? CooldownTimer {
//                        if (cooldownTicker.project ? storage.projectCooldownEnd : storage.consumeCooldownEnd) < Date.now.timeIntervalSinceReferenceDate {
//                            newTickers.remove(at: selectedTicker)
//                            selectedTicker = min(max(selectedTicker, 0), newTickers.count - 1)
//                            cooldownTicker.state = .none
//                            Storage.set(cooldownTicker.state.rawValue, for: cooldownTicker.project ? .projectTimerState : .consumeTimerState)
//                        } else if cooldownTicker.state == .active {
//                            if cooldownTicker.project ? storage.projectActive : storage.consumeActive {
//                                let newEnd = Date.now.timeIntervalSinceReferenceDate
//                                if cooldownTicker.project {
//                                    storage.projectEnd = newEnd
//                                } else {
//                                    storage.consumeEnd = newEnd
//                                }
//                                storage.storeDate(of: cooldownTicker.project ? .projectEnd : .consumeEnd, newEnd)
//                            }
//                            newTickers[selectedTicker] = CooldownTimer.getCooldownTicker(for: cooldownTicker.project)
//                        } else {
//                            cooldownTicker.visible = false
//                        }
//                    } else {
                    newTickers.remove(at: selectedTicker)
                    selectedTicker = min(max(selectedTicker, 0), newTickers.count - 1)
//                    }
					setTickers(newTickers)
					Storage.set(selectedTicker, for: .selected)
				}
			} else if event.characters == "d" {
				selectedTicker = (selectedTicker + 1) % tickers.count
				Storage.set(selectedTicker, for: .selected)
			} else if event.characters == "∂" {
				selectedTicker = (tickers.count + selectedTicker - 1) % tickers.count
				Storage.set(selectedTicker, for: .selected)
			} else if event.characters == "®" { // option r
				if let currentTicker {
					if currentTicker.offsetChange == nil {
						currentTicker.offsetType = .zero // TODO? deleting still fucks seletected ticker
						currentTicker.equivalentOffset = false
						currentTicker.offsetChange = ""
					}
				}
			} else if event.characters == "3" {
				if let currentTicker {
					if let offset = currentTicker.offsetChange {
						if !offset.starts(with: "-") {
							currentTicker.offsetChange = "-" + offset
						} else {
							currentTicker.offsetChange = String(offset.dropFirst())
						}
					} else {
						currentTicker.offsetType = .neg
						currentTicker.equivalentOffset = false
						currentTicker.offsetChange = ""
					}
				}
			} else if event.characters == "£" { // option 3
				if let currentTicker {
					currentTicker.offsetType = .pos
					currentTicker.equivalentOffset = false
					currentTicker.offsetChange = ""
				}
			} else if event.characters == "©" { // option g
				if currentTicker?.offsetChange != nil {
                    currentTicker?.resetOffset(eq: false)
				}
			} else if event.characters == "r" {
                if let currentTicker {
                    currentTicker.offsetType = .zero
                    currentTicker.equivalentOffset = true
                    if currentTicker.offsetChange == nil {
                        currentTicker.offsetChange = ""
                    }
                }
//				if let currentTicker {
//					let newTicker = currentTicker
//                    guard let start = newTicker.start else { return }
//                    var time = Date().timeIntervalSince(start) + newTicker.offset
//                    if time >= 0 { time += 900 }
//                    let change = Int(time/900)*15
//                    newTicker.offsetType = .neg
//                    newTicker.equivalentOffset = false
//                    newTicker.offsetChange = showSeconds ? "\(change).0" : "\(change)"
//                    setCurrentTicker(newTicker.offsetResolved())
//				}
            }
			updater.toggle()
			return
        } else if event.modifierFlags.contains(.option) { // TODO use hotkeys to have this trigger even out of app
            //
        }
        
//        if event.characters == "*" {
//            guard CooldownTimer.projectState == .none && CooldownTimer.project == nil else {
//                selectedTicker = tickers.count - 1
//                Storage.set(selectedTicker, for: .selected)
//                return
//            }
//            setTickers(tickers + [CooldownTimer(name: "", origin: .now, start: nil, offset: 0, visible: true, project: true, cooldown: false)])
//            selectedTicker = tickers.count - 1
//            Storage.set(selectedTicker, for: .selected)
//            updater.toggle()
//            return
//        } else if event.characters == "^" {
//            guard CooldownTimer.consumeState == .none && CooldownTimer.consume == nil else {
//                selectedTicker = tickers.count - (CooldownTimer.project == nil ? 1 : 2)
//                Storage.set(selectedTicker, for: .selected)
//                return
//            }
//            setTickers(tickers + [CooldownTimer(name: "", origin: .now, start: nil, offset: 0, visible: true, project: false, cooldown: false)])
//            selectedTicker = tickers.count - (CooldownTimer.project == nil ? 1 : 2)
//            Storage.set(selectedTicker, for: .selected)
//            updater.toggle()
//            return
//        }
		
		guard let currentTicker else { return }
    
        if event.characters == "+" {
			currentTicker.offsetType = .pos
			currentTicker.equivalentOffset = false
			currentTicker.offsetChange = ""
		} else if event.characters == "-" && currentTicker.offsetChange != "" {
			currentTicker.offsetType = .neg
			currentTicker.equivalentOffset = false
			currentTicker.offsetChange = ""
		} else if event.characters == "<" {
			currentTicker.offsetType = .zero
			currentTicker.equivalentOffset = false
			currentTicker.offsetChange = ""
		} else if event.characters == "=" {
			currentTicker.equivalentOffset.toggle()
		} else if event.specialKey == .upArrow {
			selectedTicker = max(0, selectedTicker - 1)
			Storage.set(selectedTicker, for: .selected)
		} else if event.specialKey == .downArrow {
			selectedTicker = min(tickers.count - 1, selectedTicker + 1)
			Storage.set(selectedTicker, for: .selected)
		} else if event.specialKey == .tab {
            if currentTicker.offsetChange != nil {
                setCurrentTicker(currentTicker.offsetResolved())
                return
            }
//			selectedTicker = (selectedTicker + 1) % tickers.count
//			Storage.set(selectedTicker, for: .selected)
		} else if event.specialKey == .backTab {
//			selectedTicker = (tickers.count + selectedTicker - 1) % tickers.count
//			Storage.set(selectedTicker, for: .selected)
		} else if event.specialKey == .delete {
			guard (blockTime ?? .now) <= .now else { return }
			if currentTicker.offsetChange != nil {
				if currentTicker.offsetChange == "" {
					currentTicker.offsetChange = nil
				} else {
					currentTicker.offsetChange?.removeLast()
				}
			} else if !currentTicker.name.isEmpty {
				if event.modifierFlags.contains(.option) {
					currentTicker.name = ""
				} else {
					currentTicker.name.removeLast()
				}
			}
		} else if event.specialKey == .carriageReturn {
			guard (blockTime ?? .now) <= .now else { return }
			setCurrentTicker(currentTicker.offsetResolved())
		} else if event.specialKey == nil {
			guard (blockTime ?? .now) <= .now else { return }
			if currentTicker.offsetChange != nil {
				for c in (event.characters ?? "").filter({ "0123456789.-;".contains($0) }) {
					currentTicker.offsetChange?.append(c)
				}
            } else { // if currentTicker as? CooldownTimer == nil
				currentTicker.name += event.characters ?? ""
			}
		}
		
		updater.toggle()
	}
    
    func keyUpFunc(event: NSEvent) {
        if event.specialKey == .tab {
            if let tabDown, tabDown != "" {
                let newTicker = Ticker()
                newTicker.name = tabDown
                newTicker.offsetChange = ""
                newTicker.offsetType = .neg
                setTickers([newTicker] + tickers)
                selectedTicker = 0
                Storage.set(selectedTicker, for: .selected)
                self.tabDown = nil
            }
        }
    }
	
	func storeTickers() {
		Storage.set(tickers.compactMap { $0.toDict() }, for: .tickers)
	}
}

func getCurrentTime(withDay: Bool = false) -> (day: String, time: String) {
	let comp = Calendar.current.dateComponents([.day, .hour, .minute, .second, .weekday], from: .now)
	let hours = comp.hour ?? 0
	let weekday = ["x", "u", "m", "t", "w", "r", "f", "s"][comp.weekday ?? 0]
//	let hours = ((comp.hour ?? 0) + 11) % 12 + 1 // vera's
    return (weekday + ":" + String(comp.day ?? 0) + ".", (hours == 0 ? "0." : "") + tickerString(neg: false, days: 0, hours: hours, minutes: comp.minute ?? 0, seconds: comp.second ?? 0))
//    return (weekday + ":" + String(comp.day ?? 0) + ".", (showDays ? weekday + ":" : (withDay ? "" : ",")) + tickerString(neg: false, days: showDays ? comp.day ?? 0 : 0, hours: hours, minutes: comp.minute ?? 0, seconds: comp.second ?? 0))
	
	// from base 10
	// let fraction = ((comp.minute ?? 0)*60 + (comp.second ?? 0))/36
	// return String(format: "%01d.%02d", hour, fraction)
}

//func getCurrentDTime() -> String {
//	let comp = Calendar.current.dateComponents([.hour, .minute, .second], from: .now)
//	let hour = comp.hour ?? 0
//	let fraction = ((comp.minute ?? 0)*60 + (comp.second ?? 0))/36
//	return String(format: "%01d.%02d", hour, fraction)
// //	return String(hour*100 + (comp.minute ?? 0))
//}

enum Slot: String {
    case none = ""
    case work = "work"
    case tend = "tend"
    case play = "play"
    case stream = "stream"
    
    func color() -> Color {
        switch self {
        case .none: .white
        case .work: Color(red: 0.557, green: 0.851, blue: 0.451) // #8ed973
        case .tend: Color(red: 0.427, green: 0.89, blue: 1) // #6de3ff
        case .play: Color(red: 1, green: 0.835, blue: 0.475) // #ffd579
        case .stream: Color(red: 0.741, green: 0.514, blue: 1) // #BD83FF
        }
    }
}
