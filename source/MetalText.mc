import Toybox.Lang;
import Toybox.WatchUi;

// 资源文本（只在界面 / glance 中使用，避免把资源带进后台服务）
(:glance)
module MetalText {

    function name(id as Lang.Number) as Lang.String {
        var rid = Rez.Strings.MetalGold;
        if (id == MetalsLib.SILVER) { rid = Rez.Strings.MetalSilver; }
        if (id == MetalsLib.COPPER) { rid = Rez.Strings.MetalCopper; }
        if (id == MetalsLib.PLATINUM) { rid = Rez.Strings.MetalPlatinum; }
        if (id == MetalsLib.PALLADIUM) { rid = Rez.Strings.MetalPalladium; }
        return WatchUi.loadResource(rid) as Lang.String;
    }

    function unitName(id as Lang.Number, unit as Lang.Number) as Lang.String {
        if (MetalsLib.isPoundBased(id)) {
            if (unit == MetalsLib.UNIT_CNY) { return WatchUi.loadResource(Rez.Strings.UnitCnyTon) as Lang.String; }
            return WatchUi.loadResource(Rez.Strings.UnitUsdLb) as Lang.String;
        }
        if (unit == MetalsLib.UNIT_CNY) { return WatchUi.loadResource(Rez.Strings.UnitCnyGram) as Lang.String; }
        return WatchUi.loadResource(Rez.Strings.UnitUsdOz) as Lang.String;
    }

    function shortUnit(id as Lang.Number, unit as Lang.Number) as Lang.String {
        if (MetalsLib.isPoundBased(id)) {
            if (unit == MetalsLib.UNIT_CNY) { return WatchUi.loadResource(Rez.Strings.ShortTon) as Lang.String; }
            return WatchUi.loadResource(Rez.Strings.ShortPound) as Lang.String;
        }
        if (unit == MetalsLib.UNIT_CNY) { return WatchUi.loadResource(Rez.Strings.ShortGram) as Lang.String; }
        return WatchUi.loadResource(Rez.Strings.ShortOz) as Lang.String;
    }

    function text(rezId as Lang.ResourceId) as Lang.String {
        return WatchUi.loadResource(rezId) as Lang.String;
    }
}
