import Toybox.Application.Properties;
import Toybox.Lang;

// 用户设置（Garmin Connect / Connect IQ 应用内修改）
(:background, :glance)
module AppSettings {

    const DEFAULT_GLANCE_METAL = 0;
    const DEFAULT_UNIT = 0;
    const DEFAULT_REFRESH_MINUTES = 60;

    function numberProperty(key as Lang.String, fallback as Lang.Number) as Lang.Number {
        var v = Properties.getValue(key);
        if (v instanceof Lang.Number) { return v as Lang.Number; }
        return fallback;
    }

    // 小组件显示的贵金属 0=金 1=银 2=铜 3=铂 4=钯
    function glanceMetal() as Lang.Number {
        return numberProperty("glanceMetal", DEFAULT_GLANCE_METAL);
    }

    // 0=人民币(元/克) 1=美元(美元/盎司)
    function unit() as Lang.Number {
        return numberProperty("unit", DEFAULT_UNIT);
    }

    // 后台上网刷新间隔（分钟）
    function refreshMinutes() as Lang.Number {
        return numberProperty("refreshMinutes", DEFAULT_REFRESH_MINUTES);
    }
}
