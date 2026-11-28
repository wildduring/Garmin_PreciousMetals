import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// 贵金属行情：主界面 + Glance 小组件 + 后台定时刷新
(:background, :glance)
class MetalsApp extends Application.AppBase {

    public function initialize() {
        AppBase.initialize();
    }

    public function onStart(state as Lang.Dictionary?) as Void {
        // 打开一次应用即注册后台定时刷新；间隔取设置里的 refreshMinutes（最小 5 分钟）
        try {
            var minutes = AppSettings.refreshMinutes();
            if (minutes < 5) { minutes = 5; }
            var registered = PriceStore.registeredMinutes();
            if (Background.getTemporalEventRegisteredTime() == null || registered != minutes) {
                Background.registerForTemporalEvent(new Time.Duration(minutes * 60));
                PriceStore.setRegisteredMinutes(minutes);
            }
        } catch (e) {
            System.println("temporal register failed: " + e.toString());
        }
    }

    public function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var view = new MetalsView();
        return [view, new MetalsDelegate(view)] as [WatchUi.Views, WatchUi.InputDelegates];
    }

    public function getGlanceView() as [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null {
        return [new MetalsGlanceView()] as [WatchUi.GlanceView];
    }

    public function getServiceDelegate() as [System.ServiceDelegate] {
        return [new MetalsBackgroundService()] as [System.ServiceDelegate];
    }
}

// 后台服务：定时抓行情写缓存，供 Glance 直接读取显示
(:background)
class MetalsBackgroundService extends System.ServiceDelegate {

    public function initialize() {
        ServiceDelegate.initialize();
    }

    public function onTemporalEvent() as Void {
        try {
            new MetalsApi().fetch();
        } catch (e) {
            System.println("background fetch failed: " + e.toString());
            Background.exit(null);
        }
    }
}


