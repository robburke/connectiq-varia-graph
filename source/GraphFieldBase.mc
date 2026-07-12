using Toybox.WatchUi as Ui;
using Toybox.Graphics as Gfx;
using Toybox.Activity;
using Toybox.Application as App;

// Shared engine for the Varia-Safe graph fields (v0.6 "1050-style" layout).
//
// Layout per field, side-by-side:
//   [ metric icon + BIG current number ]  on the LEFT half
//   [ rolling sparkline graph ]           on the RIGHT half, to the very edge
//
// The number lives on the left where the 1000's Varia overlay can't reach, so
// we deliberately keep NO right margin -- the graph runs under the Varia bar and
// we accept losing its far-right sliver. The number auto-sizes to the largest
// font that fits 3 digits (4 digits overflow on purpose; nobody holds 1000W).
//
// Vertical scale is dynamic (fits the window) with padding, min-span, floor
// clamp, smoothing. Colour carries absolute zone; the number is the exact value;
// the sparkline is the trend. Subclasses provide sample/barColor/minSpan/
// floorClamp/referenceValue/drawIcon (+ onConfig).
class GraphField extends Ui.DataField {

    hidden const CAP = 180;
    hidden var mBuf;
    hidden var mHead = 0;
    hidden var mCount = 0;
    hidden var mCur = 0;
    hidden var mWindow = 120;
    hidden var mMargin = 10;      // px kept clear on the right for the Varia bar
    hidden var mSmBase = null;
    hidden var mSmTop = null;
    hidden var mBg = Gfx.COLOR_WHITE;   // last system background (day=white / night=black)

    function initialize() {
        DataField.initialize();
        mBuf = new [CAP];
        for (var i = 0; i < CAP; i += 1) { mBuf[i] = 0; }
        reloadSettings();
    }

    // Read all user settings. Called on init and again from the app's
    // onSettingsChanged, so edits in Garmin Express apply live.
    function reloadSettings() {
        var a = App.getApp();
        var v = a.getProperty("windowSec");
        mWindow = (v != null) ? v : 120;
        v = a.getProperty("rmargin");
        mMargin = (v != null) ? v : 10;
        if (mWindow < 30) { mWindow = 30; }
        if (mWindow > CAP) { mWindow = CAP; }
        if (mMargin < 0) { mMargin = 0; }
        onConfig();
    }

    // overridables
    function onConfig() { }
    function sample(info) { return 0; }
    function barColor(v) { return Gfx.COLOR_DK_GRAY; }
    function minSpan() { return 20; }
    function floorClamp() { return 0; }
    function drawIcon(dc, x, y, s) { }   // metric glyph in an s-by-s box at (x,y)

    // Whether a sample counts toward the plot + autoscale. Default treats <=0 as
    // "no data" (coasting on power/cadence, no strap on HR) so it shows a gap and
    // doesn't drag the scale. Speed overrides this: 0 km/h is a real stop.
    function includeSample(v) { return v > 0; }

    // Draw the current value centered at cx, top-aligned at top, in font nf (whose
    // height is fH). Default = integer. Speed overrides for big-int + small-decimal.
    function drawNumber(dc, cx, top, nf, fH) {
        dc.setColor(fg(), Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, top, nf, mCur.format("%d"), Gfx.TEXT_JUSTIFY_CENTER);
    }

    // Auto dark mode: the Edge reports its day/night background via
    // getBackgroundColor() (flips with Display > Color Mode > Auto). The big
    // number and the neutral-grey elements follow it; zone/icon colours don't.
    function fg() { return (mBg == Gfx.COLOR_BLACK) ? Gfx.COLOR_WHITE : Gfx.COLOR_BLACK; }
    function neutral() { return (mBg == Gfx.COLOR_BLACK) ? Gfx.COLOR_LT_GRAY : Gfx.COLOR_DK_GRAY; }

    function compute(info) {
        var s = sample(info);
        if (s == null) { s = 0; }
        mCur = s;
        mBuf[mHead] = s;
        mHead = (mHead + 1) % CAP;
        if (mCount < CAP) { mCount += 1; }
    }

    // Garmin's number fonts carry large internal padding: measured on the Edge 1000
    // sim, the digit INK is ~72% of the font-box height with ~11% top padding
    // (MILD 36->25, MEDIUM 42->29, HOT 56->40, THAI_HOT 70->50). The STOCK fields
    // select and position by ink (their 56px HOT box overflows the 78px 5-up cell,
    // harmlessly, because only ink pixels are drawn). Selecting by box height is what
    // kept us one tier below stock. So: select and position by INK, like stock does.
    hidden function inkH(dc, f) { return (dc.getFontHeight(f) * 72) / 100; }
    hidden function inkTopPad(dc, f) { return (dc.getFontHeight(f) * 11) / 100; }

    hidden function pickNumFont(dc, maxW, maxInkH) {
        // Per Garmin's own layout table (device simulator.json), stock uses
        // numberThaiHot on the 4-field layout and numberHot on the 5-field layout;
        // this ink-based fit reproduces exactly that mapping at h=98/78.
        var fonts = [
            Gfx.FONT_NUMBER_THAI_HOT, Gfx.FONT_NUMBER_HOT, Gfx.FONT_NUMBER_MEDIUM,
            Gfx.FONT_NUMBER_MILD, Gfx.FONT_LARGE, Gfx.FONT_MEDIUM, Gfx.FONT_SMALL, Gfx.FONT_TINY
        ];
        for (var i = 0; i < fonts.size(); i += 1) {
            if (inkH(dc, fonts[i]) <= maxInkH && dc.getTextWidthInPixels("888", fonts[i]) <= maxW) {
                return fonts[i];
            }
        }
        return Gfx.FONT_XTINY;
    }

    // ==========================================================================
    // HOW TO TEST THE LAYOUT (hard-won 2026-07-11/12 -- do it THIS way)
    // --------------------------------------------------------------------------
    // 1. THE SIMULATOR CAN RENDER REAL MULTI-FIELD LAYOUTS. Menu: Data Fields >
    //    Layout > "5 Fields" etc. The window ignores synthetic clicks/keys, but the
    //    menu is a NATIVE Win32 menu (the sim is wxWidgets), so post the command
    //    directly:  PostMessage(hwnd, WM_COMMAND=0x111, id, 0)
    //    ids: 1 Field=6007 ... 4 Fields=6010, 5 Fields=6011 ... 10 Fields=6016.
    //    Then PrintWindow-capture (that works despite the input block), crop the
    //    device screen (offset ~(108,158) in the window, 240x400 at 1:1), and
    //    nearest-neighbour upscale to judge pixels. Seed a demo value in sample()
    //    so digits/graph show. Never guess-and-flash the device to iterate.
    //
    // 2. GROUND TRUTH FOR "WHAT DOES STOCK DO" is the device definition:
    //    %APPDATA%\Garmin\ConnectIQ\Devices\edge_1000\simulator.json -> layouts ->
    //    datafields. It lists per-layout cell geometry AND the font stock uses:
    //    Edge 1000: 4-field h=98/99 font=numberThaiHot; 5-field h=78/79 font=
    //    numberHot; label=small. Don't infer stock behaviour -- read it there.
    //
    // 3. FONT BOXES LIE; INK IS TRUTH. Measured (sim probe, digit "0"):
    //      font        box   inkH  topPad          box "888" width
    //      MILD         36    25     4                 54
    //      MEDIUM       42    29     5                 63
    //      HOT          56    40     6                 84
    //      THAI_HOT     70    50     6                ~105
    //    ink ~= 72% of box, topPad ~= 11% of box (inkH()/inkTopPad() below).
    //    Stock fits numberHot's 56px BOX in a 78px cell because it positions by
    //    ink and lets the padded box overlap; transparent-background drawText only
    //    paints ink pixels. Selecting fonts by "box <= cell budget" pins you one
    //    tier below stock -- that bug shipped twice before we measured ink.
    // ==========================================================================
    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var bg = getBackgroundColor();
        if (bg == null) { bg = Gfx.COLOR_WHITE; }
        mBg = bg;
        dc.setColor(bg, bg);
        dc.clear();

        // ----- left zone: small icon STACKED above a BIG number (digits get full width) -----
        var xL = 3;
        var graphMin = 78;                       // keep at least this much width for the graph
        var maxNumW = w - graphMin - xL;
        if (maxNumW < 24) { maxNumW = 24; }
        // Budget in INK-space (see pickNumFont): fixed slim icon allowance + margins,
        // and the largest font whose digit INK fits what's left. At the real Edge
        // 1000 cell heights this reproduces the stock tiers exactly: HOT ink 40 in
        // the 78px 5-up cell, THAI_HOT ink 50 in the 98px 4-up cell.
        var gap = 3;
        var vmargin = 6;
        var iconAllow = 16;
        var maxInk = h - iconAllow - gap - 2 * vmargin;
        if (maxInk < 12) { maxInk = 12; }
        var nf = pickNumFont(dc, maxNumW, maxInk);
        var fH = dc.getFontHeight(nf);
        var nInk = inkH(dc, nf);
        var nPad = inkTopPad(dc, nf);
        var iconS = (fH * 30) / 100;              // small icon, proportional to the number
        if (iconS < 12) { iconS = 12; }
        if (iconS > 18) { iconS = 18; }           // cap so the top icon stays label-sized
        var numColW = dc.getTextWidthInPixels("888", nf);  // stable 3-digit reserve

        // Centre the icon + digit-INK block in the cell, then convert the ink position
        // to a font-box drawText origin by subtracting the font's internal top pad.
        // The (transparent-background) box may overlap the icon or the cell edges;
        // only ink pixels get drawn, so it's harmless -- stock does exactly this.
        var contentH = iconS + gap + nInk;
        var blkTop = (h - contentH) / 2;
        if (blkTop < 2) { blkTop = 2; }
        var numTop = blkTop + iconS + gap - nPad;  // box origin so the INK starts below the icon
        // The NUMBER's position is final (derived above; do not touch). The icon is
        // placed independently: centred in the space between the cell top and the
        // digit ink, so it gets equal air above and below at any cell height.
        var inkTop = blkTop + iconS + gap;
        var iconTop = (inkTop - iconS) / 2;
        if (iconTop < 2) { iconTop = 2; }

        var colCenter = xL + numColW / 2;
        drawIcon(dc, colCenter - iconS / 2, iconTop, iconS);
        drawNumber(dc, colCenter, numTop, nf, fH);

        // ----- right: graph zone, left edge after the reserved digit column -----
        var gL = xL + numColW + 8;
        var gR = w - 1 - mMargin;
        if (gL > gR - 8) { gL = gR - 8; }
        var gW = gR - gL;
        if (gW < 8) { gW = 8; }
        var gTop = 2;
        var gBot = h - 2;
        var gH = gBot - gTop;
        if (gH < 6) { gH = 6; }

        // dynamic autoscale over the window (ignore <=0 = no data)
        var nShow = mWindow;
        if (nShow > mCount) { nShow = mCount; }
        var lo = null;
        var hi = null;
        for (var i = 0; i < nShow; i += 1) {
            var bi = (mHead - 1 - i + CAP * 2) % CAP;
            var v = mBuf[bi];
            if (!includeSample(v)) { continue; }
            if (lo == null || v < lo) { lo = v; }
            if (hi == null || v > hi) { hi = v; }
        }
        var ms = minSpan();
        var fc = floorClamp();
        var tBase;
        var tTop;
        if (lo == null) {
            tBase = fc; tTop = fc + ms;
        } else {
            var span = hi - lo;
            if (span < 1) { span = 1; }
            var pad = span / 10;
            tBase = lo - pad; tTop = hi + pad;
            if (tTop - tBase < ms) { var mid = (tTop + tBase) / 2; tBase = mid - ms / 2; tTop = mid + ms / 2; }
            if (tBase < fc) { tBase = fc; }
            if (tTop <= tBase) { tTop = tBase + ms; }
        }
        if (mSmBase == null) { mSmBase = tBase * 1.0; mSmTop = tTop * 1.0; }
        else {
            mSmBase = mSmBase + (tBase - mSmBase) / 8.0;
            mSmTop = mSmTop + (tTop - mSmTop) / 8.0;
        }
        var base = mSmBase;
        var top = mSmTop;
        var vspan = top - base;
        if (vspan < 1) { vspan = 1; }

        // bars: newest at the right edge, scrolling left
        var stepf = gW * 1.0 / mWindow;
        if (stepf < 1.0) { stepf = 1.0; }
        var bw = stepf.toNumber() + 1;
        if (bw < 1) { bw = 1; }
        for (var k = 0; k < nShow; k += 1) {
            var x = (gR - bw - (k * stepf)).toNumber();
            if (x < gL) { break; }
            var bk = (mHead - 1 - k + CAP * 2) % CAP;
            var val = mBuf[bk];
            if (!includeSample(val)) { continue; }
            var bh = (((val - base) * gH) / vspan).toNumber();
            if (bh > gH) { bh = gH; }
            if (bh < 1) { bh = 1; }
            dc.setColor(barColor(val), Gfx.COLOR_TRANSPARENT);
            dc.fillRectangle(x, gBot - bh, bw, bh);
        }

        // (Reference lines removed: with a floating auto-scale a fixed value
        // drifts vertically, and the zone colours already mark FTP / threshold.)
    }
}
