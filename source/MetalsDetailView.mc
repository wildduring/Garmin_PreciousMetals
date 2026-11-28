import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// 单个品种详情（260x260 圆形屏）
//   y=10  品种名（白）+ 代码（灰）
//   y=38  分隔线
//   y=50  大价格
//   y=96  单位
//   y=120 折合另一单位
//   y=144 较昨收胶囊（高 24）
//   y=176 更新 / 同步状态
//   y=214 分隔线 · y=222 操作提示 · 底部 数据来源
class MetalsDetailView extends WatchUi.View {

    private var mMetal as Lang.Number = 0;
    private var mFeed = new MetalsFeed();

    public function initialize(metal as Lang.Number) {
        View.initialize();
        mMetal = metal;
    }

    public function onShow() as Void {
        if (PriceStore.isStale(120)) {
            refresh();
        }
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var unit = AppSettings.unit();
        var prices = PriceStore.prices();
        var base = PriceStore.baseline();
        var fx = PriceStore.fx();
        var updated = PriceStore.updatedAt();

        var usd = MetalsLib.usdPriceOf(prices, mMetal);
        var val = MetalsLib.displayValue(mMetal, usd, fx, unit);
        var text = MetalsLib.displayText(mMetal, val, unit);

        drawTitle(dc, w);
        drawDivider(dc, w, 32, Graphics.COLOR_LT_GRAY, 100);

        // 大价格：纯数字字形优先，铜的千分位逗号改用 FONT_LARGE
        var priceFont = Graphics.FONT_NUMBER_MEDIUM;
        if (!MetalsLib.isPlainNumber(text)) { priceFont = Graphics.FONT_LARGE; }
        if (dc.getTextWidthInPixels(text, priceFont) > w - 30) { priceFont = Graphics.FONT_MEDIUM; }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, 52, priceFont, text, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, 90, Graphics.FONT_TINY, MetalText.unitName(mMetal, unit), Graphics.TEXT_JUSTIFY_CENTER);

        if (usd > 0.0) {
            var alt = MetalsLib.altValue(mMetal, usd, fx, unit);
            var line = MetalText.text(Rez.Strings.AltPrefix) + " " + MetalsLib.displayText(mMetal, alt, 1 - unit) + " " + MetalText.unitName(mMetal, 1 - unit);
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, 112, Graphics.FONT_XTINY, line, Graphics.TEXT_JUSTIFY_CENTER);
        }

        drawChangeChip(dc, w, usd, MetalsLib.usdPriceOf(base, mMetal));

        // 更新时间 / 同步状态
        var lineColor = Graphics.COLOR_DK_GRAY;
        var status = "";
        if (mFeed.isRunning()) {
            status = MetalText.text(Rez.Strings.Sync);
            lineColor = Graphics.COLOR_ORANGE;
        } else if (mFeed.hasFailed()) {
            status = MetalText.text(Rez.Strings.Failed);
            lineColor = Graphics.COLOR_ORANGE;
        } else if (updated > 0) {
            status = MetalText.text(Rez.Strings.Updated) + " " + MetalsLib.formatClock(updated);
            lineColor = Graphics.COLOR_LT_GRAY;
        }
        dc.setColor(lineColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, 166, Graphics.FONT_XTINY, status, Graphics.TEXT_JUSTIFY_CENTER);

        // 底部：分隔线 + 操作提示 + 数据来源
        drawDivider(dc, w, 200, Graphics.COLOR_DK_GRAY, 120);
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, 208, Graphics.FONT_XTINY, MetalText.text(Rez.Strings.PressRefresh), Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(w / 2, 232, Graphics.FONT_XTINY, MetalText.text(Rez.Strings.Source), Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawTitle(dc, w) as Void {
        var name = MetalText.name(mMetal);
        var code = MetalsLib.symbol(mMetal);
        var nameW = dc.getTextWidthInPixels(name, Graphics.FONT_SMALL);
        var codeW = dc.getTextWidthInPixels(code, Graphics.FONT_TINY);
        var x0 = (w - (nameW + 7 + codeW)) / 2;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0, 8, Graphics.FONT_SMALL, name, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0 + nameW + 7, 14, Graphics.FONT_TINY, code, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function drawDivider(dc, w, y, color, halfWidth) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(w / 2 - halfWidth, y, w / 2 + halfWidth, y);
    }

    private function drawChangeChip(dc, w, usd, baseUsd) as Void {
        if (usd <= 0.0 || baseUsd <= 0.0) { return; }

        var pct = MetalsLib.changePercent(usd, baseUsd);
        var chipColor = Graphics.COLOR_LT_GRAY;
        if (pct > 0.0049) { chipColor = Graphics.COLOR_RED; }
        if (pct < -0.0049) { chipColor = Graphics.COLOR_GREEN; }

        var label = MetalText.text(Rez.Strings.SincePrevClose);
        var labelW = dc.getTextWidthInPixels(label, Graphics.FONT_XTINY);
        var chipText = MetalsLib.formatChange(pct);
        var chipW = dc.getTextWidthInPixels(chipText, Graphics.FONT_TINY) + 20;
        var totalW = labelW + 8 + chipW;
        var cx = (w - totalW) / 2;
        var y = 134;
        var chipH = 24;

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, y + 6, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT);

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(cx + labelW + 8, y, chipW, chipH);
        dc.setColor(chipColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + labelW + 8 + chipW / 2, y + 1, Graphics.FONT_TINY, chipText, Graphics.TEXT_JUSTIFY_CENTER);
    }

    public function nextMetal(delta as Lang.Number) as Void {
        var idx = mMetal + delta;
        if (idx < 0) { idx = MetalsLib.COUNT - 1; }
        if (idx > MetalsLib.COUNT - 1) { idx = 0; }
        mMetal = idx;
        WatchUi.requestUpdate();
    }

    public function refresh() as Void {
        if (mFeed.isRunning()) { return; }
        mFeed.fetch();
        WatchUi.requestUpdate();
    }
}

class MetalsDetailDelegate extends WatchUi.BehaviorDelegate {

    private var mView as MetalsDetailView;

    public function initialize(view as MetalsDetailView) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    public function onSelect() as Lang.Boolean {
        mView.refresh();
        return true;
    }

    public function onNext() as Lang.Boolean {
        mView.nextMetal(1);
        return true;
    }

    public function onPrevious() as Lang.Boolean {
        mView.nextMetal(-1);
        return true;
    }

    public function onKey(evt as WatchUi.KeyEvent) as Lang.Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_UP) {
            mView.nextMetal(-1);
            return true;
        }
        if (key == WatchUi.KEY_DOWN) {
            mView.nextMetal(1);
            return true;
        }
        return false;
    }

    public function onSwipe(evt as WatchUi.SwipeEvent) as Lang.Boolean {
        var dir = evt.getDirection();
        if (dir == WatchUi.SWIPE_LEFT) {
            mView.nextMetal(1);
            return true;
        }
        if (dir == WatchUi.SWIPE_RIGHT) {
            mView.nextMetal(-1);
            return true;
        }
        return false;
    }

    public function onTap(evt as WatchUi.ClickEvent) as Lang.Boolean {
        mView.refresh();
        return true;
    }

    public function onBack() as Lang.Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}



