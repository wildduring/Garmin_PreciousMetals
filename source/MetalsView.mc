import Toybox.Graphics;
import Toybox.System;
import Toybox.Lang;
import Toybox.WatchUi;

// 主界面：五种贵金属一览（260x260 圆形屏）
//   y=1    应用名（FONT_TINY 白，居中）
//   y=29   单位 + 更新时间（FONT_XTINY 灰，居中）
//   y=46   表头分隔线
//   y=48   起五行，行高 36：名称（FONT_SMALL 灰，左）+ 价格（FONT_MEDIUM 白，右）
//   y=232  状态行（同步中 / 网络失败）
class MetalsView extends WatchUi.View {

    private var mIndex as Lang.Number = 0;
    private var mFeed = new MetalsFeed();
    private var mHeight as Lang.Number = 260;

    public function initialize() {
        View.initialize();
    }

    public function onShow() as Void {
        try {
            if (PriceStore.isStale(120)) { refresh(); }
        } catch (e) {
            System.println("onShow error: " + e.toString());
        }
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        try {
            drawScreen(dc);
        } catch (e) {
            PriceStore.note("U " + e.toString());
            System.println("draw failed: " + e.toString());
            try {
                drawError(dc, e.toString());
            } catch (e2) {
            }
        }
    }

    private function drawError(dc, msg) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, 20, Graphics.FONT_XTINY, "ERROR", Graphics.TEXT_JUSTIFY_CENTER);
        var chunk = 24;
        var i = 0;
        var y = 40;
        var text = msg;
        while (i < 5 && i * chunk < text.length()) {
            var end = (i + 1) * chunk;
            if (end > text.length()) { end = text.length(); }
            dc.drawText(w / 2, y, Graphics.FONT_XTINY, text.substring(i * chunk, end), Graphics.TEXT_JUSTIFY_CENTER);
            i += 1;
            y += 14;
        }
    }

    private function drawScreen(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        mHeight = h;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var unit = AppSettings.unit();
        var prices = PriceStore.prices();
        var fx = PriceStore.fx();
        var updated = PriceStore.updatedAt();

        drawHeader(dc, w, unit, updated);
        drawRows(dc, w, h, unit, prices, fx);
        drawStatus(dc, w, h);
    }

    private function drawHeader(dc, w, unit, updated) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, 1, Graphics.FONT_TINY, MetalText.text(Rez.Strings.AppName), Graphics.TEXT_JUSTIFY_CENTER);

        var sub = MetalText.unitName(MetalsLib.GOLD, unit);
        if (updated > 0) { sub = sub + "    " + MetalsLib.formatClock(updated); }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, 29, Graphics.FONT_XTINY, sub, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(52, 46, w - 52, 46);
    }

    public function rowTop() as Lang.Number {
        return 48;
    }

    public function rowHeight(h as Lang.Number) as Lang.Number {
        var rh = (h - rowTop() - 32) / MetalsLib.COUNT;
        if (rh < 30) { rh = 30; }
        return rh;
    }

    private function drawRows(dc, w, h, unit, prices, fx) as Void {
        var top = rowTop();
        var rh = rowHeight(h);
        var left = 44;
        var right = w - 70;
        var suffixRight = w - 56;

        var i = 0;
        while (i < MetalsLib.COUNT) {
            var y = top + i * rh;

            if (i == mIndex) {
                dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(40, y + 3, 180, rh - 6);
                dc.setColor(Graphics.COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(40, y + 3, 3, rh - 6);
            }

            var nameColor = Graphics.COLOR_LT_GRAY;
            if (i == mIndex) { nameColor = Graphics.COLOR_WHITE; }
            dc.setColor(nameColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(left, y + 9, Graphics.FONT_SMALL, MetalsLib.code(i), Graphics.TEXT_JUSTIFY_LEFT);

            var usd = MetalsLib.usdPriceOf(prices, i);
            var val = MetalsLib.displayValue(i, usd, fx, unit);
            var text = MetalsLib.displayText(i, val, unit);
            if (MetalsLib.isPoundBased(i) && val >= 10000.0) { text = MetalsLib.displayTextCompact(i, val, unit); }

            var yPrice = y + 5;
            var priceFont = Graphics.FONT_MEDIUM;
            var priceRight = right;

            // 铜的单位与其它四个不同，用小字后缀贴在价格右侧
            if (MetalsLib.isPoundBased(i) && val > 0.0) {
                var suf = MetalText.shortUnit(i, unit);
                dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
                dc.drawText(suffixRight, y + 17, Graphics.FONT_XTINY, suf, Graphics.TEXT_JUSTIFY_RIGHT);
                priceRight = right - 6;
            }

            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(priceRight, yPrice, priceFont, text, Graphics.TEXT_JUSTIFY_RIGHT);

            i += 1;
        }
    }

    private function drawStatus(dc, w, h) as Void {
        // 上一次运行的异常记录（正常情况下为空），显示出来方便排查
        var note = PriceStore.noteText();
        if (note.length() > 0) {
            dc.setColor(Graphics.COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
            var cut = note;
            if (note.length() > 26) { cut = note.substring(0, 26); }
            dc.drawText(w / 2, h - 40, Graphics.FONT_XTINY, cut, Graphics.TEXT_JUSTIFY_CENTER);
            if (note.length() > 26) {
                var rest = note.substring(26, note.length());
                if (rest.length() > 26) { rest = rest.substring(0, 26); }
                dc.drawText(w / 2, h - 26, Graphics.FONT_XTINY, rest, Graphics.TEXT_JUSTIFY_CENTER);
            }
            return;
        }

        var status = "";
        var statusColor = Graphics.COLOR_LT_GRAY;
        if (mFeed.isRunning()) {
            status = MetalText.text(Rez.Strings.Sync);
        } else if (mFeed.hasFailed()) {
            status = MetalText.text(Rez.Strings.Failed);
            statusColor = Graphics.COLOR_ORANGE;
        }
        if (status.length() > 0) {
            dc.setColor(statusColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h - 26, Graphics.FONT_XTINY, status, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    public function moveSelection(delta as Lang.Number) as Void {
        var idx = mIndex + delta;
        if (idx < 0) { idx = 0; }
        if (idx > MetalsLib.COUNT - 1) { idx = MetalsLib.COUNT - 1; }
        mIndex = idx;
        WatchUi.requestUpdate();
    }

    public function tapAt(x as Lang.Number, y as Lang.Number) as Lang.Boolean {
        var top = rowTop();
        var rh = rowHeight(mHeight);
        if (y < top) { return false; }
        var idx = (y - top) / rh;
        if (idx >= 0 && idx < MetalsLib.COUNT) {
            mIndex = idx;
            openSelected();
            return true;
        }
        return false;
    }

    public function openSelected() as Void {
        var view = new MetalsDetailView(mIndex);
        WatchUi.pushView(view, new MetalsDetailDelegate(view), WatchUi.SLIDE_LEFT);
    }

    public function refresh() as Void {
        if (mFeed.isRunning()) { return; }
        mFeed.fetch();
        WatchUi.requestUpdate();
    }
}

class MetalsDelegate extends WatchUi.BehaviorDelegate {

    private var mView as MetalsView;

    public function initialize(view as MetalsView) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    public function onNext() as Lang.Boolean {
        mView.moveSelection(1);
        return true;
    }

    public function onPrevious() as Lang.Boolean {
        mView.moveSelection(-1);
        return true;
    }

    // 部分机型（带触屏的 fenix 8）上下键直接以 KEY_UP / KEY_DOWN 上报，
    // 只实现 onNext/onPrevious 会没有反应，这里一并处理
    public function onKey(evt as WatchUi.KeyEvent) as Lang.Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_UP) {
            mView.moveSelection(-1);
            return true;
        }
        if (key == WatchUi.KEY_DOWN) {
            mView.moveSelection(1);
            return true;
        }
        return false;
    }

    // 触屏上滑 / 下滑也能换行
    public function onSwipe(evt as WatchUi.SwipeEvent) as Lang.Boolean {
        var dir = evt.getDirection();
        if (dir == WatchUi.SWIPE_DOWN) {
            mView.moveSelection(1);
            return true;
        }
        if (dir == WatchUi.SWIPE_UP) {
            mView.moveSelection(-1);
            return true;
        }
        return false;
    }

    public function onSelect() as Lang.Boolean {
        mView.openSelected();
        return true;
    }

    public function onTap(evt as WatchUi.ClickEvent) as Lang.Boolean {
        var coords = evt.getCoordinates();
        return mView.tapAt(coords[0], coords[1]);
    }
}






