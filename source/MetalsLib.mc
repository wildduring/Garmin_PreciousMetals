import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;

// 纯计算 / 格式化工具：不引用任何资源，方便同时编译进前台、glance 与后台服务
(:background, :glance)
module MetalsLib {

    const COUNT = 5;

    const GOLD = 0;
    const SILVER = 1;
    const COPPER = 2;
    const PLATINUM = 3;
    const PALLADIUM = 4;

    const UNIT_CNY = 0;
    const UNIT_USD = 1;

    const TROY_OUNCE_GRAMS = 31.1034768;
    const POUNDS_PER_TONNE = 2204.622622;

    // 行情代码（gold-api.com）
    function symbol(id as Lang.Number) as Lang.String {
        if (id == SILVER) { return "XAG"; }
        if (id == COPPER) { return "HG"; }
        if (id == PLATINUM) { return "XPT"; }
        if (id == PALLADIUM) { return "XPD"; }
        return "XAU";
    }

    // 列表用的极短代号（中文名在手表字体里宽度固定且偏大，一行放不下）
    function code(id as Lang.Number) as Lang.String {
        if (id == SILVER) { return "Ag"; }
        if (id == COPPER) { return "Cu"; }
        if (id == PLATINUM) { return "Pt"; }
        if (id == PALLADIUM) { return "Pd"; }
        return "Au";
    }

    // 铜以“美元/磅”报价，其余为“美元/金衡盎司”
    function isPoundBased(id as Lang.Number) as Lang.Boolean {
        return id == COPPER;
    }

    function toFloat(value as Lang.Object or Null) as Lang.Float {
        if (value instanceof Lang.Float) { return value as Lang.Float; }
        if (value instanceof Lang.Double) { return (value as Lang.Double).toFloat(); }
        if (value instanceof Lang.Number) { return (value as Lang.Number).toFloat(); }
        if (value instanceof Lang.Long) { return (value as Lang.Long).toFloat(); }
        return 0.0;
    }

    function toNumber(value as Lang.Object or Null) as Lang.Number {
        if (value instanceof Lang.Number) { return value as Lang.Number; }
        if (value instanceof Lang.Long) { return (value as Lang.Long).toNumber(); }
        if (value instanceof Lang.Double) { return (value as Lang.Double).toNumber(); }
        if (value instanceof Lang.Float) { return (value as Lang.Float).toNumber(); }
        return 0;
    }

    function usdPriceOf(prices as Lang.Dictionary, id as Lang.Number) as Lang.Float {
        return toFloat(prices[symbol(id)]);
    }

    // 把美元报价换算成目标单位
    // 人民币模式：金银铂钯 -> 元/克；铜 -> 元/吨
    // 美元模式：金银铂钯 -> 美元/盎司；铜 -> 美元/磅
    function displayValue(id as Lang.Number, usd as Lang.Float, fx as Lang.Float, unit as Lang.Number) as Lang.Float {
        if (unit == UNIT_USD) { return usd; }
        if (usd <= 0.0) { return 0.0; }
        if (fx <= 0.0) { return 0.0; }
        if (isPoundBased(id)) { return usd * fx * POUNDS_PER_TONNE; }
        return (usd * fx) / TROY_OUNCE_GRAMS;
    }

    // 另一种单位下的数值（详情页做“折合”显示）
    function altValue(id as Lang.Number, usd as Lang.Float, fx as Lang.Float, unit as Lang.Number) as Lang.Float {
        if (unit == UNIT_USD) {
            return displayValue(id, usd, fx, UNIT_CNY);
        }
        return displayValue(id, usd, fx, UNIT_USD);
    }

    function decimalsFor(id as Lang.Number, unit as Lang.Number, value as Lang.Float) as Lang.Number {
        if (unit == UNIT_CNY && id == COPPER) { return 0; }
        if (id == COPPER) { return 3; }
        if (value >= 10.0) { return 2; }
        return 3;
    }

    function formatValue(value as Lang.Float, decimals as Lang.Number) as Lang.String {
        if (decimals == 0) { return value.format("%.0f"); }
        if (decimals == 1) { return value.format("%.1f"); }
        if (decimals == 2) { return value.format("%.2f"); }
        return value.format("%.3f");
    }

    // 只处理非负整数串的千分位
    function groupThousands(text as Lang.String) as Lang.String {
        var len = text.length();
        var out = "";
        var i = 0;
        while (i < len) {
            if (i > 0 && ((len - i) % 3) == 0) { out += ","; }
            out += text.substring(i, i + 1);
            i += 1;
        }
        return out;
    }

    function displayText(id as Lang.Number, value as Lang.Float, unit as Lang.Number) as Lang.String {
        if (value <= 0.0) { return "--"; }
        var decimals = decimalsFor(id, unit, value);
        var ip = value.toNumber();
        var head = groupThousands(ip.toString());
        if (decimals == 0) { return head; }
        var fracText = formatValue(value - ip.toFloat(), decimals);
        return head + fracText.substring(1, fracText.length());
    }

    // 列表里空间紧张，五位以上的整数不带千分位，避免压到左侧代号
    function displayTextCompact(id as Lang.Number, value as Lang.Float, unit as Lang.Number) as Lang.String {
        if (value <= 0.0) { return "--"; }
        var decimals = decimalsFor(id, unit, value);
        var ip = value.toNumber();
        var head = ip.toString();
        if (decimals == 0) { return head; }
        var fracText = formatValue(value - ip.toFloat(), decimals);
        return head + fracText.substring(1, fracText.length());
    }

    // 纯数字串（只有数字和一个小数点）才能用 FONT_NUMBER_* 系列字形
    function isPlainNumber(text as Lang.String) as Lang.Boolean {
        if (text.length() == 0) { return false; }
        var i = 0;
        while (i < text.length()) {
            var ch = text.substring(i, i + 1);
            if (ch != "0" && ch != "1" && ch != "2" && ch != "3" && ch != "4"
                && ch != "5" && ch != "6" && ch != "7" && ch != "8" && ch != "9" && ch != ".") {
                return false;
            }
            i += 1;
        }
        return true;
    }

    function changePercent(current as Lang.Float, baseline as Lang.Float) as Lang.Float {
        if (baseline <= 0.0) { return 0.0; }
        if (current <= 0.0) { return 0.0; }
        return ((current - baseline) / baseline) * 100.0;
    }

    function formatChange(pct as Lang.Float) as Lang.String {
        var abs = pct;
        if (abs < 0.0) { abs = -abs; }
        if (abs < 0.005) { return "0.00%"; }
        var sign = "+";
        if (pct < 0.0) { sign = "-"; }
        return sign + formatValue(abs, 2) + "%";
    }

    function formatClock(when as Lang.Number) as Lang.String {
        if (when <= 0) { return "--:--"; }
        var info = Time.Gregorian.info(new Time.Moment(when), Time.FORMAT_SHORT);
        return info.hour.format("%02d") + ":" + info.min.format("%02d");
    }

    function dayKey(when as Lang.Number) as Lang.String {
        var info = Time.Gregorian.info(new Time.Moment(when), Time.FORMAT_SHORT);
        return info.year.format("%04d") + "-" + info.month.format("%02d") + "-" + info.day.format("%02d");
    }

    function ageMinutes(when as Lang.Number) as Lang.Number {
        if (when <= 0) { return -1; }
        var delta = Time.now().value() - when;
        if (delta < 0) { return 0; }
        return delta / 60;
    }
}
