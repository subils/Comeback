// Draws every image in docs/: icon, hero, before, after, social, and dialog (the
// author's portfolio card, only written when a second folder is given).
// Run it with docs/src/render.sh. AppKit only: no browser, nothing to install.
// Coordinates start at the top left.
import AppKit
typealias Ctx = CGContext
let P3 = CGColorSpace(name: CGColorSpace.sRGB)!

// MARK: Drawing kit

func hex(_ v: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: P3, components: [CGFloat(v>>16&255)/255, CGFloat(v>>8&255)/255, CGFloat(v&255)/255, a])! }
func R(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) -> CGRect { CGRect(x:x,y:y,width:w,height:h) }
func P(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }

func render(_ w: Int, _ h: Int, scale: CGFloat = 1, _ draw: (Ctx) -> Void) -> CGImage {
    let W = Int(CGFloat(w)*scale), H = Int(CGFloat(h)*scale)
    let c = CGContext(data:nil,width:W,height:H,bitsPerComponent:8,bytesPerRow:0,space:P3,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high
    c.translateBy(x:0,y:CGFloat(H)); c.scaleBy(x:scale,y:-scale); draw(c); return c.makeImage()! }
func save(_ i: CGImage, _ p: String) {
    let r = NSBitmapImageRep(cgImage:i); try! r.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:p)) }
func put(_ c: Ctx, _ i: CGImage, _ r: CGRect) { c.saveGState(); c.translateBy(x:r.minX,y:r.maxY); c.scaleBy(x:1,y:-1); c.draw(i,in:R(0,0,r.width,r.height)); c.restoreGState() }

/// Apple's continuous corner: points of the curve for radius 1.
private let k: [(CGFloat,CGFloat)] = [(1.52866483,0),(1.08849296,0),(0.86840694,0),(0.63149379,0.07491139),(0.37282383,0.16905956),(0.16905956,0.37282383),(0.07491139,0.63149379),(0,0.86840694),(0,1.08849296),(0,1.52866483)]
/// Rectangle with continuous corners: one radius, or TL, TR, BR, BL.
func squircle(_ r: CGRect, _ q: [CGFloat]) -> CGPath {
    let p = CGMutablePath(); let q = q.count == 1 ? [q[0],q[0],q[0],q[0]] : q
    func pt(_ i:Int,_ c:Int)->CGPoint { let (a,b)=k[i], s=q[c]
        switch c { case 0: return P(r.minX+b*s, r.minY+a*s)  
                   case 1: return P(r.maxX-a*s, r.minY+b*s)
                   case 2: return P(r.maxX-b*s, r.maxY-a*s)
                   default: return P(r.minX+a*s, r.maxY-b*s) } }
    for c in 0..<4 { if c==0 { p.move(to:pt(0,c)) } else { p.addLine(to:pt(0,c)) }
        if q[c] > 0 { for j in [1,4,7] { p.addCurve(to:pt(j+2,c),control1:pt(j,c),control2:pt(j+1,c)) } } }
    p.closeSubpath(); return p }
/// A shadow alone, without the body, so it leaves no fringe at the edges.
func cast(_ c: Ctx,_ p: CGPath,_ col:CGColor,dx:CGFloat=0,dy:CGFloat,blur:CGFloat) {
    let s=abs(c.ctm.a), far:CGFloat=6000; var t=CGAffineTransform(translationX:-far,y:0); c.saveGState()
    c.setShadow(offset:CGSize(width:(dx+far)*s,height:-dy*s),blur:blur*s,color:col); fill(c,p.copy(using:&t)!,hex(0)); c.restoreGState() }
func grad(_ c: Ctx,_ cols:[(CGFloat,CGColor)],_ a:CGPoint,_ b:CGPoint) {
    c.drawLinearGradient(CGGradient(colorsSpace:P3,colors:cols.map{$0.1} as CFArray,locations:cols.map{$0.0})!,start:a,end:b,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation]) }
func glow(_ c: Ctx,_ col:CGColor,_ at:CGPoint,_ rad:CGFloat,sx:CGFloat=1,sy:CGFloat=1,rot:CGFloat=0) {
    c.saveGState(); c.translateBy(x:at.x,y:at.y); c.rotate(by:rot); c.scaleBy(x:sx,y:sy)
    let n=12; let cols=(0...n).map{ i->CGColor in let t=CGFloat(i)/CGFloat(n); return col.copy(alpha: col.alpha*pow(cos(t * .pi/2),2))! }
    c.drawRadialGradient(CGGradient(colorsSpace:P3,colors:cols as CFArray,locations:(0...n).map{CGFloat($0)/CGFloat(n)})!,startCenter:.zero,startRadius:0,endCenter:.zero,endRadius:rad,options:[]); c.restoreGState() }
func clip(_ c: Ctx,_ p: CGPath,_ f:()->Void) { c.saveGState(); c.addPath(p); c.clip(); f(); c.restoreGState() }
func fill(_ c: Ctx,_ p: CGPath,_ cols:[(CGFloat,CGColor)],_ a:CGPoint,_ b:CGPoint) { clip(c,p){ grad(c,cols,a,b) } }
func fill(_ c: Ctx,_ p: CGPath,_ col:CGColor) { c.addPath(p); c.setFillColor(col); c.fillPath() }
/// Light or shade inside the edge.
func inner(_ c: Ctx,_ p: CGPath,_ col:CGColor,dx:CGFloat=0,dy:CGFloat,blur:CGFloat,mode:CGBlendMode = .normal) {
    let s=abs(c.ctm.a); clip(c,p){ c.setBlendMode(mode); c.beginTransparencyLayer(auxiliaryInfo:nil)
        c.setShadow(offset:CGSize(width:dx*s,height:-dy*s),blur:blur*s,color:col)
        let o=CGMutablePath(); o.addRect(p.boundingBox.insetBy(dx:-300,dy:-300)); o.addPath(p)
        c.addPath(o); c.setFillColor(col.copy(alpha:1)!); c.fillPath(using:.evenOdd); c.endTransparencyLayer() } }
/// A line of light along the inside of the edge.
func rim(_ c: Ctx,_ p: CGPath,_ w:CGFloat,_ cols:[(CGFloat,CGColor)],_ a:CGPoint,_ b:CGPoint) {
    clip(c,p){ c.addPath(p); c.setLineWidth(w*2); c.replacePathWithStrokedPath(); c.clip(); grad(c,cols,a,b) } }
func text(_ c: Ctx,_ s:String,_ at:CGPoint,_ size:CGFloat,_ w:NSFont.Weight,_ col:CGColor,kern:CGFloat=0) {
    let l=CTLineCreateWithAttributedString(NSAttributedString(string:s,attributes:[.font:NSFont.systemFont(ofSize:size,weight:w),.foregroundColor:NSColor(cgColor:col)!,.kern:kern]))
    c.saveGState(); c.textMatrix = CGAffineTransform(scaleX:1,y:-1); c.textPosition=at; CTLineDraw(l,c); c.restoreGState() }

// MARK: The mark

func poly(_ q:[CGPoint])->CGPath { let p=CGMutablePath(); p.addLines(between:q); p.closeSubpath(); return p }
/// A symmetric boomerang: a smooth spine, arms that taper, round tips.
/// Returns the outline, the outer face and the inner face.
func boomerang(tip:CGFloat,mid:CGFloat,reach:CGFloat,bend:CGFloat,soft:CGFloat,rot:CGFloat)->(CGPath,CGPath,CGPath) {
 let n=600; var ax:[CGPoint]=[],o:[CGPoint]=[],i:[CGPoint]=[]
 func at(_ t:CGFloat)->CGPoint { P(-(sqrt(soft*soft+pow(t*bend,2))-soft), t*reach) }
 for j in 0...n { let t=CGFloat(j)/CGFloat(n)*2-1, a=at(t), dx = -(t*bend*bend)/sqrt(soft*soft+pow(t*bend,2)), dy=reach, l=hypot(dx,dy)
  let w=tip+(mid-tip)*pow(cos(t * .pi/2),1.5), nx=dy/l, ny = -dx/l
  ax.append(a); o.append(P(a.x+nx*w,a.y+ny*w)); i.append(P(a.x-nx*w,a.y-ny*w)) }
 func cap(_ c:CGPoint,_ from:CGPoint,_ to:CGPoint,_ sgn:CGFloat)->[CGPoint] { let a0=atan2(from.y-c.y,from.x-c.x), r=hypot(from.x-c.x,from.y-c.y); return (0...40).map{ let a=a0+sgn * .pi*CGFloat($0)/40; return P(c.x+cos(a)*r,c.y+sin(a)*r) } }
 let end=cap(ax[n],o[n],i[n],1), start=cap(ax[0],i[0],o[0],1)
 let whole=poly(o+end+i.reversed()+start)
 let out=poly(o+Array(end[0...20])+ax.reversed()+Array(start[20...40])), inn=poly(ax+Array(end[20...40])+i.reversed()+Array(start[0...20]))
 var r=CGAffineTransform(rotationAngle:rot); let b=whole.copy(using:&r)!.boundingBoxOfPath
 var m=CGAffineTransform(translationX:512-b.midX,y:512-b.midY).rotated(by:rot)
 return (whole.copy(using:&m)!,out.copy(using:&m)!,inn.copy(using:&m)!) }

/// The boomerang, carved in two faces with a ridge, on a porcelain tile.
func icon(_ c:Ctx) {
 let tile=squircle(R(100,100,824,824),[185]), shade:UInt32=0x6A3A22
 cast(c,tile,hex(0,0.32),dy:12,blur:24)
 clip(c,tile) {
  grad(c,[(0,hex(0xFFFFFF)),(0.45,hex(0xF3F1EF)),(1,hex(0xD8D3CE))],P(200,100),P(760,924)); glow(c,hex(0xFFFFFF,0.26),P(230,130),560)
  let (whole,outer,inside)=boomerang(tip:45,mid:85,reach:246,bend:250,soft:130,rot:-0.30), b=whole.boundingBoxOfPath
  let s=P(b.minX,b.minY), e=P(b.maxX,b.maxY)
  cast(c,whole,hex(shade,0.30),dx:10,dy:34,blur:60); cast(c,whole,hex(shade,0.30),dx:2,dy:6,blur:12)
  fill(c,whole,[(0,hex(0xFFB36B)),(0.5,hex(0xFF7A33)),(1,hex(0xEE4F1C))],s,e)
  fill(c,inside,[(0,hex(0xF2702A)),(0.5,hex(0xD94A14)),(1,hex(0xAE2F08))],s,e)
  rim(c,outer,3,[(0,hex(0xffffff,0.75)),(0.6,hex(0xffffff,0.35)),(1,hex(0xffffff,0.1))],s,e)
  rim(c,whole,3.5,[(0,hex(0xffffff,0.9)),(0.5,hex(0xffffff,0.3)),(1,hex(0xffffff,0.08))],s,e) }
 inner(c,tile,hex(shade,0.16),dy:-10,blur:22)
 rim(c,tile,3,[(0,hex(0xffffff,0.55)),(0.3,hex(0xffffff,0.2)),(1,hex(0xffffff,0.12))],P(512,100),P(512,924)) }

// MARK: Scenes

let ink=hex(0x1C1A19), body=hex(0x4A4542), quiet=hex(0x857E79), accent=hex(0xEE5A1E), hair=hex(0x1C1A19,0.10)
func rect(_ r:CGRect)->CGPath { CGPath(rect:r,transform:nil) }
func mono(_ c:Ctx,_ s:String,_ x:CGFloat,_ y:CGFloat,_ col:CGColor,_ w:NSFont.Weight = .regular) {
 let l=CTLineCreateWithAttributedString(NSAttributedString(string:s,attributes:[.font:NSFont.monospacedSystemFont(ofSize:19,weight:w),.foregroundColor:NSColor(cgColor:col)!]))
 c.saveGState(); c.textMatrix=CGAffineTransform(scaleX:1,y:-1); c.textPosition=P(x,y); CTLineDraw(l,c); c.restoreGState() }
/// A pane with its conversation back.
func pane(_ c:Ctx,_ r:CGRect,_ dir:String,_ ask:[String],_ answer:[String]) {
 let x=r.minX+30; var y=r.minY+46
 mono(c,"✻",x,y,accent,.semibold); mono(c,"Claude Code",x+24,y,ink,.semibold); mono(c,dir,x+168,y,quiet); y+=46
 mono(c,"❯",x,y,quiet); for s in ask { mono(c,s,x+24,y,ink,.medium); y+=29 }; y+=16
 fill(c,CGPath(ellipseIn:R(x+1,y-11,10,10),transform:nil),accent); for s in answer { mono(c,s,x+24,y,body); y+=29 }
 let b=squircle(R(x,r.maxY-76,r.width-60,48),[10]); fill(c,b,hex(0xFFFFFF)); rim(c,b,1,[(0,hair),(1,hair)],P(0,0),P(1,1))
 mono(c,"❯",x+16,r.maxY-45,quiet); fill(c,rect(R(x+42,r.maxY-63,10,22)),accent) }
/// A pane after a restart, without Comeback: an empty shell.
func shell(_ c:Ctx,_ r:CGRect) {
 mono(c,"Last login: Tue Dec 22 09:41:07",r.minX+30,r.minY+46,quiet)
 mono(c,"~/code/shop",r.minX+30,r.minY+88,quiet); mono(c,"%",r.minX+168,r.minY+88,ink); fill(c,rect(R(r.minX+192,r.minY+70,10,22)),ink) }
let ask=["the checkout total is off","by a cent on some carts"], answer=["Found it. Tax was rounded on each","line, not on the subtotal.","Fixed in cart/totals.ts."]
func window(_ c:Ctx,_ w:CGRect,shadow:(CGFloat,CGFloat,CGFloat),_ content:()->Void) {
 let g=squircle(w,[22]); cast(c,g,hex(0x6A3A22,shadow.0),dy:shadow.1,blur:shadow.2)
 fill(c,g,hex(0xFCFBFA))
 clip(c,g) { fill(c,rect(R(w.minX,w.minY,w.width,58)),hex(0xF3F0ED)); fill(c,rect(R(w.minX,w.minY+58,w.width,1)),hair)
  for i in 0..<3 { fill(c,CGPath(ellipseIn:R(w.minX+24+CGFloat(i)*30,w.minY+20,18,18),transform:nil),hex(0xD9D3CE)) }
  content() }
 rim(c,g,1.5,[(0,hex(0x6A3A22,0.12)),(1,hex(0x6A3A22,0.22))],P(0,w.minY),P(0,w.maxY)) }
func three(_ c:Ctx,_ x:CGFloat,_ y:CGFloat) {
 window(c,R(x,y,1240,760),shadow:(0.30,34,80)) {
  fill(c,rect(R(x+630,y+58,1,702)),hair); fill(c,rect(R(x+631,y+400,609,1)),hair)
  pane(c,R(x,y+58,630,702),"~/code/shop",ask,answer)
  pane(c,R(x+631,y+58,609,342),"~/code/api",["why is /orders slow?"],["The new index is never used.","Removed the cast."])
  pane(c,R(x+631,y+401,609,359),"~/notes",["write the changelog"],["Done. 14 entries, by area."]) } }
func backdrop(_ c:Ctx,_ w:CGFloat,_ h:CGFloat) { fill(c,rect(R(0,0,w,h)),[(0,hex(0xFEFDFC)),(0.55,hex(0xF6F0EB)),(1,hex(0xF0D9C8))],P(0,0),P(w*0.75,h*1.1)) }

// MARK: Images

let out=CommandLine.arguments[1]+"/"
let mark=render(1024,1024,icon)
save(mark,out+"icon.png")
save(render(1600,996,scale:1.125) { c in clip(c,squircle(R(0,0,1600,996),[46])) { backdrop(c,1600,996); three(c,180,112) } },out+"hero.png")
for (name,isAfter) in [("before",false),("after",true)] {
 save(render(630,450,scale:4.0/3) { c in let w=R(15,12,600,420); window(c,w,shadow:(0.26,6,14)) { let r=R(15,70,600,362); if isAfter { pane(c,r,"~/code/shop",ask,answer) } else { shell(c,r) } } },out+name+".png") }
save(render(1280,640) { c in backdrop(c,1280,640); put(c,mark,R(96,150,340,340))
 text(c,"Comeback",P(484,300),92,.bold,ink,kern:-2.8)
 text(c,"Restart your Mac.",P(489,370),36,.regular,hex(0x6F6762)); text(c,"Claude Code picks up where it left off.",P(489,418),36,.regular,hex(0x6F6762)) },out+"social.png")
if CommandLine.arguments.count>2 { save(render(1600,1000) { c in backdrop(c,1600,1000); three(c,110,110); put(c,mark,R(1150,600,370,370)) },CommandLine.arguments[2]+"/comeback-dialog.png") }
