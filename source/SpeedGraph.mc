using Toybox.Application as App;
using Toybox.WatchUi as Ui;
using Toybox.Graphics as Gfx;
using Toybox.System;

// Varia-Safe Speed: double-chevron icon, dynamic scale, single blue bars.
// Speed has no universal "zones" the way power/HR/cadence do, so the bars are one
// calm blue throughout; the sparkline shape (autoscale) still carries the trend.
// The number is rendered big-integer + small-decimal (like the stock Distance
// field's "3.17 km") so the digit weight matches the other rows on a 5-up screen.
// Units follow the device (km/h metric / mph statute); no unit text, same as the
// other fields (bpm/W/rpm are all implicit).
class SpeedField extends GraphField {
    hidden var mFactor;   // m/s -> display units

    function initialize() { GraphField.initialize(); }

    function onConfig() {
        // 3.6 = m/s -> km/h; 2.2369363 = m/s -> mph
        mFactor = 3.6;
        var ds = System.getDeviceSettings();
        if (ds != null && ds.distanceUnits == System.UNIT_STATUTE) { mFactor = 2.2369363; }
    }

    function sample(info) {
        if (!(info has :currentSpeed) || info.currentSpeed == null) { return 0; }
        return info.currentSpeed * mFactor;   // m/s -> km/h or mph
    }

    // 0 km/h is a real stop, not "no data": plot it and let it scale.
    function includeSample(v) { return v >= 0; }

    function minSpan() { return 15; }   // one stop shouldn't blow up the scale
    function floorClamp() { return 0; }
    function barColor(v) { return Gfx.COLOR_BLUE; }

    // Big integer + small decimal, bottom-aligned: "31" large, ".2" small.
    function drawNumber(dc, cx, top, nf, fH) {
        var val = mCur;
        if (val < 0) { val = 0; }
        var whole = val.toNumber();
        var tenths = ((val - whole) * 10.0 + 0.5).toNumber();
        if (tenths >= 10) { tenths = 0; whole += 1; }
        var bigStr = whole.format("%d");
        var decStr = "." + tenths.format("%d");

        var sf = smallFont(dc, fH);
        var sfH = dc.getFontHeight(sf);
        var wBig = dc.getTextWidthInPixels(bigStr, nf);
        // Centre the BIG digits on cx (so the icon above lines up with them) and let
        // the small decimal hang off to the right into the digit-column slack.
        var x0 = cx - wBig / 2;

        dc.setColor(fg(), Gfx.COLOR_TRANSPARENT);
        dc.drawText(x0, top, nf, bigStr, Gfx.TEXT_JUSTIFY_LEFT);
        // Align the small decimal's digit ink to the big number's ink bottom:
        // number ink bottom ~= top + 83% of fH (11% pad + 72% ink); text-font digit
        // ink bottom ~= 78% of its box. Solve for the small box's top.
        var decTop = top + (fH * 83) / 100 - (sfH * 78) / 100;
        dc.drawText(x0 + wBig, decTop, sf, decStr, Gfx.TEXT_JUSTIFY_LEFT);
    }

    // Largest TEXT font (guaranteed to carry ".") whose height is <= ~62% of the
    // big number's height, so the decimal reads as a subordinate suffix.
    hidden function smallFont(dc, fH) {
        var target = (fH * 62) / 100;
        var fonts = [Gfx.FONT_LARGE, Gfx.FONT_MEDIUM, Gfx.FONT_SMALL, Gfx.FONT_TINY, Gfx.FONT_XTINY];
        var best = Gfx.FONT_XTINY;
        var bestH = 0;
        for (var i = 0; i < fonts.size(); i += 1) {
            var hh = dc.getFontHeight(fonts[i]);
            if (hh <= target && hh > bestH) { bestH = hh; best = fonts[i]; }
        }
        return best;
    }

    // Single THICC chevron ">" (motion / fast), blue, filled. One bold wedge reads
    // better at label size than two thin ones, and solid polygons stay crisp on the
    // 240x400 panel where stroked diagonals alias into mush.
    function drawIcon(dc, x, y, s) {
        dc.setColor(Gfx.COLOR_BLUE, Gfx.COLOR_TRANSPARENT);
        var cy = y + s / 2;
        var x0 = x + (16 * s) / 100;    // left edge
        var xt = x + (88 * s) / 100;    // tip
        var xn = x + (44 * s) / 100;    // inner notch (deeper = thiccer arms)
        var hh = (42 * s) / 100;        // half-height
        dc.fillPolygon([
            [x0, cy - hh],
            [xt, cy],
            [x0, cy + hh],
            [xn, cy]
        ]);
    }
}

class SpeedGraphApp extends App.AppBase {
    hidden var mView;
    function initialize() { AppBase.initialize(); }
    function onStart(s) { }
    function onStop(s) { }
    function getInitialView() { mView = new SpeedField(); return [ mView ]; }
    function onSettingsChanged() { if (mView != null) { mView.reloadSettings(); } Ui.requestUpdate(); }
}
