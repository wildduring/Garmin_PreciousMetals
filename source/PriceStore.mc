import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// 行情缓存（对象存储）：价格、汇率、更新时间、昨日基准价
(:background, :glance)
module PriceStore {

    const K_PRICES = "pm_prices";
    const K_FX = "pm_fx";
    const K_TIME = "pm_time";
    const K_DAY = "pm_day";
    const K_BASE = "pm_base";
    const K_REG = "pm_reg";
    const K_NOTE = "pm_note";

    // 诊断用：把最近的异常信息写进存储，重新启动后仍可读出来定位问题
    function note(msg as Lang.String) as Void {
        try { Storage.setValue(K_NOTE, msg); } catch (e) { }
    }

    function noteText() as Lang.String {
        var v = Storage.getValue(K_NOTE);
        if (v instanceof Lang.String) { return v as Lang.String; }
        return "";
    }

    function clearNote() as Void {
        try { Storage.setValue(K_NOTE, ""); } catch (e) { }
    }

    function prices() as Lang.Dictionary {
        var v = Storage.getValue(K_PRICES);
        if (v instanceof Lang.Dictionary) { return v as Lang.Dictionary; }
        return {};
    }

    function fx() as Lang.Float {
        return MetalsLib.toFloat(Storage.getValue(K_FX));
    }

    function updatedAt() as Lang.Number {
        return MetalsLib.toNumber(Storage.getValue(K_TIME));
    }

    function baseline() as Lang.Dictionary {
        var v = Storage.getValue(K_BASE);
        if (v instanceof Lang.Dictionary) { return v as Lang.Dictionary; }
        return {};
    }

    function registeredMinutes() as Lang.Number {
        return MetalsLib.toNumber(Storage.getValue(K_REG));
    }

    function setRegisteredMinutes(minutes as Lang.Number) as Void {
        Storage.setValue(K_REG, minutes);
    }

    function isStale(seconds as Lang.Number) as Lang.Boolean {
        var t = updatedAt();
        if (t <= 0) { return true; }
        var now = Time.now().value();
        return (now - t) > seconds;
    }

    // 单个键写入带保护：真机上若某个值类型不被对象存储接受，只丢一个键，不拖垮整个应用
    function store(key as Lang.String, value as Lang.Object) as Lang.Boolean {
        try {
            Storage.setValue(key, value);
            return true;
        } catch (e) {
            System.println("storage set " + key + " failed: " + e.toString());
            note("S " + key + " " + e.toString());
            return false;
        }
    }

    // 写入最新行情；跨日时把当前价格冻结为“昨收”基准
    function commit(newPrices as Lang.Dictionary, newFx as Lang.Float, when as Lang.Number) as Void {
        var stored = prices();
        var oldDay = Storage.getValue(K_DAY);
        var today = MetalsLib.dayKey(when);

        if (!(oldDay instanceof Lang.String) || (oldDay as Lang.String) != today) {
            if (stored.size() > 0) {
                store(K_BASE, stored);
            }
            store(K_DAY, today);
        }

        var keys = newPrices.keys();
        var i = 0;
        while (i < keys.size()) {
            var key = keys[i];
            if (key instanceof Lang.String) {
                stored[key as Lang.String] = newPrices[key];
            }
            i += 1;
        }

        store(K_PRICES, stored);
        // 首次安装、当天尚无基准时，把当前价当作基准，保证“较昨收”区域布局稳定（显示 0.00%）
        if (!(Storage.getValue(K_BASE) instanceof Lang.Dictionary)) {
            store(K_BASE, stored);
        }
        if (newFx > 0.0) {
            store(K_FX, newFx);
        }
        if (store(K_TIME, MetalsLib.toNumber(when))) {
            // 写入成功说明本轮没有再出错，清掉上次记录的错误提示
            clearNote();
        }
    }
}
