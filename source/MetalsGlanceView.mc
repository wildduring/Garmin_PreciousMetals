import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// 小组件（Glance）。实测画布为 198x81，被锚定在圆屏顶部（设备 y≈3..84），
// 因此靠近顶部时可用宽度很窄，越往下越宽 —— 所有内容必须水平居中排布。
//   y=8   品种名 + 涨跌幅（同一行、双色）
//   y=20  大字价格（居中，字号按可用宽度自适应）
//   y=62  短单位 · 更新时间（居中一行）
(:glance)
class MetalsGlanceView extends WatchUi.GlanceView {

    public function initialize() {
        GlanceView.initialize();
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        try {
            render(dc);
        } catch (e) {
            PriceStore.note("G " + e.toString());
            System.println("glance failed: " + e.toString());
        }
    }

    private function render(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var idx = AppSettings.glanceMetal();
        if (idx < 0 || idx >= MetalsLib.COUNT) { idx = 0; }
        var unit = AppSettings.unit();

        var prices = PriceStore.prices();
        var base = PriceStore.baseline();
        var fx = PriceStore.fx();
        var updated = PriceStore.updatedAt();

        var usd = MetalsLib.usdPriceOf(prices, idx);
        var val = MetalsLib.displayValue(idx, usd, fx, unit);
        var text = MetalsLib.displayText(idx, val, unit);

        // ---- 顶部：品种名 + 涨跌幅，整行居中 ----
        var name = MetalText.name(idx);
        var chg = "";
        var chgColor = Graphics.COLOR_LT_GRAY;
        var baseUsd = MetalsLib.usdPriceOf(base, idx);
        if (usd > 0.0 && baseUsd > 0.0) {
            var pct = MetalsLib.changePercent(usd, baseUsd);
            chg = MetalsLib.formatChange(pct);
            if (pct > 0.0049) { chgColor = Graphics.COLOR_RED; }
            if (pct < -0.0049) { chgColor = Graphics.COLOR_GREEN; }
        }

        var nameW = dc.getTextWidthInPixels(name, Graphics.FONT_XTINY);
        var chgW = 0;
        if (chg.length() > 0) { chgW = dc.getTextWidthInPixels(chg, Graphics.FONT_XTINY); }
        var gap = 6;
        var totalW = nameW;
        if (chgW > 0) { totalW = nameW + gap + chgW; }
        var x0 = (w - totalW) / 2;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0, 8, Graphics.FONT_XTINY, name, Graphics.TEXT_JUSTIFY_LEFT);
        if (chgW > 0) {
            dc.setColor(chgColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x0 + nameW + gap, 8, Graphics.FONT_XTINY, chg, Graphics.TEXT_JUSTIFY_LEFT);
        }

        // ---- 中部：大字价格 ----
        var maxW = w - 34;
        var font = Graphics.FONT_NUMBER_MEDIUM;
        var ty = 20;
        if (!MetalsLib.isPlainNumber(text) || dc.getTextWidthInPixels(text, font) > maxW) {
            font = Graphics.FONT_LARGE;
            ty = 28;
        }
        if (dc.getTextWidthInPixels(text, font) > maxW) {
            font = Graphics.FONT_MEDIUM;
            ty = 33;
        }
        if (dc.getTextWidthInPixels(text, font) > maxW) {
            font = Graphics.FONT_SMALL;
            ty = 38;
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, ty, font, text, Graphics.TEXT_JUSTIFY_CENTER);

        // ---- 底部：短单位 · 时间 ----
        var footY = 62;
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        if (updated > 0 && usd > 0.0) {
            var foot = MetalText.shortUnit(idx, unit) + " · " + MetalsLib.formatClock(updated);
            dc.drawText(w / 2, footY, Graphics.FONT_XTINY, foot, Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            dc.drawText(w / 2, footY, Graphics.FONT_XTINY, MetalText.text(Rez.Strings.OpenApp), Graphics.TEXT_JUSTIFY_CENTER);
        }
    }
}
