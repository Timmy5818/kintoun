// Mac 安裝檔（.pkg）裡「選擇功能」那一頁：兩張有圖的卡片，照系統語言顯示。
// Apple 的安裝程式不讓外掛直接改勾選結果，所以把選擇寫成一個小檔案，安裝後的腳本（tools/package.sh）再去讀。
// 文字和圖片跟 Windows 安裝檔共用 packaging/setup。
#import <InstallerPlugins/InstallerPlugins.h>

static NSString *const kChoice = @"Library/Preferences/io.github.timmy5818.kumohane.setup";
static NSString *const kMarks = @"/Library/Application Support/KumohaneAI/components";

/// 系統語言 → texts.json 的代碼
static NSString *Lang(NSDictionary *all) {
  for (NSString *raw in NSLocale.preferredLanguages) {
    NSString *l = raw.lowercaseString;
    if ([l hasPrefix:@"zh"]) return [l containsString:@"hans"] || [l hasPrefix:@"zh-cn"] || [l hasPrefix:@"zh-sg"] ? @"cn" : @"zh";
    l = [l componentsSeparatedByString:@"-"].firstObject;
    if ([l isEqual:@"tl"]) l = @"fil";
    if (all[l]) return l;
  }
  return @"en";
}

@interface KMCard : NSButton
@property(nonatomic) NSImage *back, *shot;
@property(nonatomic) NSRect at;
@property(nonatomic, copy) NSString *name, *text;
@property(nonatomic) BOOL rtl;
@end

@implementation KMCard
- (BOOL)isFlipped { return YES; }
- (BOOL)on { return self.state == NSControlStateValueOn; }
- (void)drawRect:(NSRect)dirty {
  const CGFloat w = self.bounds.size.width, h = self.bounds.size.height, ph = w * .54;
  NSColor *blue = [NSColor colorWithSRGBRed:.227 green:.31 blue:.816 alpha:1];
  NSBezierPath *edge = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds, 1, 1) xRadius:10 yRadius:10];
  [NSGraphicsContext saveGraphicsState];
  [edge addClip];
  [NSColor.controlBackgroundColor setFill];
  NSRectFill(self.bounds);
  const CGFloat a = self.on ? 1 : .35;
  [NSBezierPath clipRect:NSMakeRect(0, 0, w, ph)];
  const NSSize b = self.back.size;
  const CGFloat bh = b.width * ph / w;
  [self.back drawInRect:NSMakeRect(0, 0, w, ph) fromRect:NSMakeRect(0, (b.height - bh) / 2, b.width, bh) operation:NSCompositingOperationSourceOver fraction:a respectFlipped:YES hints:nil];
  [self.shot drawInRect:self.at fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:a respectFlipped:YES hints:@{NSImageHintInterpolation : @(NSImageInterpolationHigh)}];
  [NSGraphicsContext restoreGraphicsState];

  // 勾選框
  const CGFloat bx = self.rtl ? w - 12 - 16 : 12, by = ph + 11;
  NSBezierPath *box = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(bx + .5, by + .5, 15, 15) xRadius:4 yRadius:4];
  if (self.on) {
    [blue setFill];
    [box fill];
    NSBezierPath *v = [NSBezierPath bezierPath];
    [v moveToPoint:NSMakePoint(bx + 4, by + 8.5)];
    [v lineToPoint:NSMakePoint(bx + 7, by + 11.5)];
    [v lineToPoint:NSMakePoint(bx + 12, by + 5)];
    v.lineWidth = 1.8;
    v.lineCapStyle = NSLineCapStyleRound;
    [NSColor.whiteColor setStroke];
    [v stroke];
  } else {
    [NSColor.tertiaryLabelColor setStroke];
    [box stroke];
  }

  NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
  ps.baseWritingDirection = self.rtl ? NSWritingDirectionRightToLeft : NSWritingDirectionLeftToRight;
  ps.alignment = NSTextAlignmentNatural;
  const NSRect r = NSMakeRect(self.rtl ? 10 : 36, ph + 9, w - 46, h - ph - 14);
  NSMutableAttributedString *s = [[NSMutableAttributedString alloc] initWithString:[self.name stringByAppendingString:@"\n"] attributes:@{NSFontAttributeName : [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold], NSForegroundColorAttributeName : NSColor.labelColor, NSParagraphStyleAttributeName : ps}];
  // 說明太長就縮小一點，每種語言都要看得完
  for (CGFloat f = 11; f >= 9; f -= .5) {
    NSMutableAttributedString *t = [s mutableCopy];
    [t appendAttributedString:[[NSAttributedString alloc] initWithString:self.text attributes:@{NSFontAttributeName : [NSFont systemFontOfSize:f], NSForegroundColorAttributeName : NSColor.secondaryLabelColor, NSParagraphStyleAttributeName : ps}]];
    if (f <= 9 || [t boundingRectWithSize:NSMakeSize(r.size.width, 1000) options:NSStringDrawingUsesLineFragmentOrigin].size.height <= r.size.height) {
      [t drawWithRect:r options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingTruncatesLastVisibleLine];
      break;
    }
  }
  [(self.on ? blue : NSColor.separatorColor) setStroke];
  edge.lineWidth = 2;
  [edge stroke];
}
- (void)drawFocusRingMask { [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:10 yRadius:10] fill]; }
@end

@interface KMPane : InstallerPane
@property(nonatomic) KMCard *chat, *pet;
@property(nonatomic) NSTextField *note;
@property(nonatomic) NSDictionary *t;
@end

@implementation KMPane
- (NSString *)title { return self.t[@"q"] ?: @"Kumohane AI"; }

- (NSTextField *)label:(NSString *)s size:(CGFloat)size color:(NSColor *)c frame:(NSRect)f {
  NSTextField *l = [NSTextField wrappingLabelWithString:s];
  l.selectable = NO;
  l.font = [NSFont systemFontOfSize:size];
  l.textColor = c;
  l.frame = f;
  l.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
  return l;
}

- (KMCard *)card:(NSString *)k from:(NSString *)art frame:(NSRect)f back:(NSString *)back crop:(CGRect)crop at:(NSRect)at rtl:(BOOL)rtl on:(BOOL)on {
  KMCard *c = [[KMCard alloc] initWithFrame:f];
  [c setButtonType:NSButtonTypeToggle];
  c.bordered = NO;
  c.title = c.name = self.t[k]; // 名稱也給旁白讀
  c.text = self.t[[k stringByAppendingString:@"d"]];
  c.accessibilityHelp = c.text;
  c.accessibilityRole = NSAccessibilityCheckBoxRole;
  c.rtl = rtl;
  c.at = at;
  c.back = [[NSImage alloc] initWithContentsOfFile:[art stringByAppendingPathComponent:back]];
  c.state = on ? NSControlStateValueOn : NSControlStateValueOff;
  c.target = self;
  c.action = @selector(changed);
  NSImage *all = [[NSImage alloc] initWithContentsOfFile:[art stringByAppendingPathComponent:[NSString stringWithFormat:@"pic-%@.webp", self.t[@"lang"]]]];
  CGImageRef cg = [all CGImageForProposedRect:NULL context:nil hints:nil], cut = cg ? CGImageCreateWithImageInRect(cg, crop) : NULL;
  if (cut) {
    c.shot = [[NSImage alloc] initWithCGImage:cut size:crop.size];
    CGImageRelease(cut);
  }
  return c;
}

// 物件由 Pane.xib 建立；內容在這裡排
- (void)awakeFromNib {
  [super awakeFromNib];
  if (self.chat) return;
  NSString *art = [[NSBundle bundleForClass:self.class].resourcePath stringByAppendingPathComponent:@"setup"];
  NSData *d = [NSData dataWithContentsOfFile:[art stringByAppendingPathComponent:@"texts.json"]];
  NSDictionary *all = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : @{};
  NSString *l = Lang(all);
  NSMutableDictionary *t = [NSMutableDictionary dictionaryWithDictionary:all[l] ?: @{}];
  t[@"lang"] = l;
  self.t = t;
  const BOOL rtl = [l isEqual:@"ar"] || [l isEqual:@"ur"];

  // 裝過了：照現在裝的打勾
  NSFileManager *fm = NSFileManager.defaultManager;
  BOOL chat = [fm fileExistsAtPath:[kMarks stringByAppendingPathComponent:@"chat"]], pet = [fm fileExistsAtPath:[kMarks stringByAppendingPathComponent:@"pet"]];
  if (!chat && !pet) chat = pet = YES;

  const CGFloat W = 418, H = 330, w = 199;
  NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, W, H)];
  v.userInterfaceLayoutDirection = rtl ? NSUserInterfaceLayoutDirectionRightToLeft : NSUserInterfaceLayoutDirectionLeftToRight;
  NSTextField *sub = [self label:t[@"sub"] ?: @"" size:12 color:NSColor.secondaryLabelColor frame:NSMakeRect(0, H - 40, W, 34)];
  sub.baseWritingDirection = rtl ? NSWritingDirectionRightToLeft : NSWritingDirectionLeftToRight;
  [v addSubview:sub];
  const NSRect a = NSMakeRect(0, 50, w, H - 96), b = NSMakeRect(W - w, 50, w, H - 96);
  self.chat = [self card:@"chat" from:art frame:rtl ? b : a back:@"night.jpg" crop:CGRectMake(1120, 0, 1120, 740) at:NSMakeRect(12, 12, 230, 152) rtl:rtl on:chat];
  self.pet = [self card:@"pet" from:art frame:rtl ? a : b back:@"day.jpg" crop:CGRectMake(720, 1502, 660, 752) at:NSMakeRect((w - 88) / 2, 4, 88, 100) rtl:rtl on:pet];
  [v addSubview:self.chat];
  [v addSubview:self.pet];
  self.note = [self label:t[@"need"] ?: @"" size:12 color:NSColor.systemRedColor frame:NSMakeRect(0, 20, W, 20)];
  self.note.alignment = NSTextAlignmentCenter;
  [v addSubview:self.note];
  self.contentView = v;
  self.chat.nextKeyView = self.pet;
  self.initialKeyView = self.firstKeyView = self.chat;
  self.lastKeyView = self.pet;
}

- (void)changed {
  const BOOL any = self.chat.on || self.pet.on;
  self.note.hidden = any;
  self.nextEnabled = any;
}

- (void)didEnterPane:(InstallerSectionDirection)dir {
  [self changed];
#ifdef SHOT
  // 開發用：存成圖、寫下選擇，不用真的按
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
    NSView *v = self.contentView.window.contentView ?: self.contentView;
    NSBitmapImageRep *r = [v bitmapImageRepForCachingDisplayInRect:v.bounds];
    [v cacheDisplayInRect:v.bounds toBitmapImageRep:r];
    [[r representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Preferences/km-shot.png"] atomically:YES];
    self.pet.state = NSControlStateValueOff;
    [self shouldExitPane:InstallerDirectionForward];
  });
#endif
}

- (BOOL)shouldExitPane:(InstallerSectionDirection)dir {
  if (dir != InstallerDirectionForward) return YES;
  NSString *s = [NSString stringWithFormat:@"%@%@", self.chat.on ? @"chat\n" : @"", self.pet.on ? @"pet\n" : @""];
  [s writeToFile:[NSHomeDirectory() stringByAppendingPathComponent:kChoice] atomically:YES encoding:NSUTF8StringEncoding error:nil];
  return YES;
}
@end

@interface KMSection : InstallerSection
@end

@implementation KMSection
- (NSString *)title { return @"Kumohane AI"; }
@end
