import AppKit
import ApplicationServices
guard CommandLine.arguments.count > 2, let pid = pid_t(CommandLine.arguments[1]), AXIsProcessTrusted() else {
    FileHandle.standardError.write(Data("Usage: swift tools/review-ui.swift <pid> dump|windows|press|type|key|global [value]. Local Accessibility access is required.\n".utf8))
    exit(2)
}
let app = AXUIElementCreateApplication(pid)
func read(_ element:AXUIElement,_ key:String) -> CFTypeRef? {
 var value:CFTypeRef?; AXUIElementCopyAttributeValue(element,key as CFString,&value); return value
}
func string(_ e:AXUIElement,_ key:String) -> String { read(e,key) as? String ?? "" }
func children(_ e:AXUIElement) -> [AXUIElement] { read(e,kAXChildrenAttribute) as? [AXUIElement] ?? [] }
func walk(_ e:AXUIElement,_ depth:Int=0) {
 if depth>14 {return}
 if string(e,kAXRoleAttribute)=="AXMenuBarItem", !["File","Format"].contains(string(e,kAXTitleAttribute)) {return}
 let role=string(e,kAXRoleAttribute), title=string(e,kAXTitleAttribute), desc=string(e,kAXDescriptionAttribute)
 if !title.isEmpty || !desc.isEmpty || !string(e,kAXValueAttribute).isEmpty { print(String(repeating:" ",count:depth)+"\(role): \(title) | \(desc) | \(string(e,kAXValueAttribute))") }
 for c in children(e) {walk(c,depth+1)}
}
func find(_ e:AXUIElement,_ name:String,_ depth:Int=0) -> AXUIElement? {
 if depth>18{return nil}
 if string(e,kAXRoleAttribute)=="AXMenuBarItem", string(e,kAXTitleAttribute)=="Apple" {return nil}
 if string(e,kAXTitleAttribute)==name || string(e,kAXDescriptionAttribute)==name || string(e,kAXValueAttribute)==name {return e}
 for c in children(e) {if let found=find(c,name,depth+1){return found}}
 return nil
}
if CommandLine.arguments.count>3, CommandLine.arguments[2]=="inspect" {
 guard let e=find(app,CommandLine.arguments[3]) else {exit(1)}
 for key in [kAXTitleAttribute,kAXEnabledAttribute,kAXMenuItemCmdCharAttribute,kAXMenuItemCmdModifiersAttribute] {print("\(key)=\(String(describing:read(e,key)))")}
} else if CommandLine.arguments.count>3, CommandLine.arguments[2]=="exists" {
 guard find(app,CommandLine.arguments[3]) != nil else {exit(1)}
} else if CommandLine.arguments.count>2, CommandLine.arguments[2]=="cursor" {
 let point=CGEvent(source:nil)!.location;print("\(point.x),\(point.y)")
} else if CommandLine.arguments.count>3, CommandLine.arguments[2]=="move" {
 let values=CommandLine.arguments[3].split(separator:",").compactMap {Double($0)}
 guard values.count==2 else {exit(2)}
 let event=CGEvent(mouseEventSource:nil,mouseType:.mouseMoved,mouseCursorPosition:CGPoint(x:values[0],y:values[1]),mouseButton:.left)!
 event.flags=[];event.post(tap:.cghidEventTap)
} else if CommandLine.arguments.count>4, CommandLine.arguments[2]=="expect" {
 guard let e=find(app,CommandLine.arguments[3]), string(e,kAXValueAttribute)==CommandLine.arguments[4] else {print("Expected selection unavailable");exit(1)}
 print("selection verified")
} else if CommandLine.arguments.count>3, CommandLine.arguments[2]=="drag" {
 let values=CommandLine.arguments[3].split(separator:",").compactMap {Double($0)}
 guard values.count==4 else {exit(2)}
 let flags:CGEventFlags = CommandLine.arguments.count>4 && CommandLine.arguments[4]=="shift" ? .maskShift:[]
 let points=[CGPoint(x:values[0],y:values[1]),CGPoint(x:values[0]+values[2],y:values[1]+values[3])]
 for (type,point) in [(CGEventType.leftMouseDown,points[0]),(.leftMouseDragged,points[1]),(.leftMouseUp,points[1])] {
  let event=CGEvent(mouseEventSource:nil,mouseType:type,mouseCursorPosition:point,mouseButton:.left)!
  event.flags=flags;event.setIntegerValueField(.mouseEventClickState,value:1);event.post(tap:.cghidEventTap)
  RunLoop.current.run(until:Date().addingTimeInterval(0.1))
 }
} else if CommandLine.arguments.count>3, CommandLine.arguments[2]=="global" {
 if let window=find(app,"Freeshots Synthetic Capture Probe") { AXUIElementPerformAction(window,kAXRaiseAction as CFString) }
 NSRunningApplication(processIdentifier:pid)?.activate(options:[])
 RunLoop.current.run(until:Date().addingTimeInterval(0.2))
 if CommandLine.arguments.count>4 {
  let values=CommandLine.arguments[4].split(separator:",").compactMap {Double($0)}
  guard values.count==2 else {exit(2)}
  let point=CGPoint(x:values[0],y:values[1])
  let rows=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] ?? []
  let top=rows.first { row in
   guard let b=row[kCGWindowBounds as String] as? [String:Any], let x=b["X"] as? NSNumber,let y=b["Y"] as? NSNumber,
         let w=b["Width"] as? NSNumber,let h=b["Height"] as? NSNumber else {return false}
   return CGRect(x:x.doubleValue,y:y.doubleValue,width:w.doubleValue,height:h.doubleValue).contains(point) && (row[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1 > 0
  }
  guard (top?[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value==pid else {print("Synthetic source is not at the test point; no click sent");exit(3)}
  for type in [CGEventType.leftMouseDown,.leftMouseUp] {
   let event=CGEvent(mouseEventSource:nil,mouseType:type,mouseCursorPosition:point,mouseButton:.left)!
   event.flags=[];event.setIntegerValueField(.mouseEventClickState,value:1);event.post(tap:.cghidEventTap)
   RunLoop.current.run(until:Date().addingTimeInterval(0.1))
  }
 }
 let deadline=Date().addingTimeInterval(2)
 while NSWorkspace.shared.frontmostApplication?.processIdentifier != pid && Date()<deadline {
  NSRunningApplication(processIdentifier:pid)?.activate(options:[])
  RunLoop.current.run(until:Date().addingTimeInterval(0.1))
 }
 guard NSWorkspace.shared.frontmostApplication?.processIdentifier==pid else { print("Source test app did not activate");exit(3) }
 let code=CGKeyCode(CommandLine.arguments[3])!
 for down in [true,false] {let event=CGEvent(keyboardEventSource:nil,virtualKey:code,keyDown:down)!;event.flags=[.maskCommand,.maskAlternate,.maskControl,.maskShift];event.post(tap:.cghidEventTap)}
} else if CommandLine.arguments.count>2, CommandLine.arguments[2]=="windows" {
 let rows=CGWindowListCopyWindowInfo(.optionOnScreenOnly,kCGNullWindowID) as? [[String:Any]] ?? []
 for row in rows where (row[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value==pid {
  if let id=row[kCGWindowNumber as String] as? NSNumber {print(id.uint32Value)}
 }
} else if CommandLine.arguments.count>3, CommandLine.arguments[2]=="type" {
 NSRunningApplication(processIdentifier:pid)?.activate(options:[])
 let units=Array(CommandLine.arguments[3].utf16)
 let down=CGEvent(keyboardEventSource:nil,virtualKey:0,keyDown:true)!
 let up=CGEvent(keyboardEventSource:nil,virtualKey:0,keyDown:false)!
 units.withUnsafeBufferPointer { down.keyboardSetUnicodeString(stringLength:units.count,unicodeString:$0.baseAddress); up.keyboardSetUnicodeString(stringLength:units.count,unicodeString:$0.baseAddress) }
 down.postToPid(pid);up.postToPid(pid)
} else if CommandLine.arguments.count>3, CommandLine.arguments[2]=="key" {
 NSRunningApplication(processIdentifier:pid)?.activate(options:[])
 let code=CGKeyCode(CommandLine.arguments[3])!
 for isDown in [true,false] { let event=CGEvent(keyboardEventSource:nil,virtualKey:code,keyDown:isDown)!;if CommandLine.arguments.count>4 {event.flags = .maskCommand};event.postToPid(pid) }
} else if CommandLine.arguments.count>3, CommandLine.arguments[2]=="press" {
 guard let e=find(app,CommandLine.arguments[3]) else { print("Control not found");exit(1) }
 NSRunningApplication(processIdentifier:pid)?.activate(options:[])
 let result=AXUIElementPerformAction(e,kAXPressAction as CFString)
 print("press",result.rawValue)
 if result != .success {exit(1)}
} else {walk(app)}
