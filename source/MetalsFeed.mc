import Toybox.Communications;
import Toybox.PersistedContent;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// 前台行情抓取：金 / 银 / 铜 / 铂 / 钯（gold-api.com，免 API Key）+ 美元兑人民币汇率
// Connect IQ 同时挂起的请求数量有限，这里用串行链式请求：
// 先逐个取 5 种金属，最后取汇率，全部回来后再统一写缓存。
class MetalsFeed {

    private var mRunning as Lang.Boolean = false;
    private var mFailed as Lang.Boolean = false;
    private var mPrices as Lang.Dictionary = {};
    private var mFx as Lang.Float = 0.0;
    private var mHits as Lang.Number = 0;
    private var mNext as Lang.Number = 0;

    public function initialize() {
    }

    public function isRunning() as Lang.Boolean {
        return mRunning;
    }

    public function hasFailed() as Lang.Boolean {
        return mFailed;
    }

    public function fetch() as Void {
        if (mRunning) { return; }
        mRunning = true;
        mFailed = false;
        mPrices = {};
        mFx = 0.0;
        mHits = 0;
        mNext = 0;
        nextMetal();
    }

    private function options() as Lang.Dictionary {
        return {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
    }

    private function request(url as Lang.String, callback) as Void {
        try {
            Communications.makeWebRequest(url, null, options(), callback);
        } catch (e) {
            mRunning = false;
            mFailed = true;
            System.println("request failed: " + e.toString());
            WatchUi.requestUpdate();
        }
    }

    private function nextMetal() as Void {
        if (mNext >= MetalsLib.COUNT) {
            requestFx();
            return;
        }
        var idx = mNext;
        mNext += 1;
        request("https://api.gold-api.com/price/" + MetalsLib.symbol(idx), method(:onMetal));
    }

    private function requestFx() as Void {
        request("https://open.er-api.com/v6/latest/USD", method(:onFx));
    }

    private function done() as Void {
        mRunning = false;
        mFailed = mHits <= 0;
        if (mHits > 0) {
            try {
                PriceStore.commit(mPrices, mFx, Time.now().value());
            } catch (e) {
                PriceStore.note("C " + e.toString());
                System.println("commit failed: " + e.toString());
            }
        }
        WatchUi.requestUpdate();
    }

    public function onFx(code as Lang.Number, data as Lang.ByteArray or Lang.Dictionary or Lang.String or PersistedContent.Iterator or Null) as Void {
        if (code == 200 && data instanceof Lang.Dictionary) {
            var body = data as Lang.Dictionary;
            var rates = body["rates"];
            if (rates instanceof Lang.Dictionary) {
                var cny = MetalsLib.toFloat((rates as Lang.Dictionary)["CNY"]);
                if (cny > 0.0) { mFx = cny; }
            }
        }
        done();
    }

    public function onMetal(code as Lang.Number, data as Lang.ByteArray or Lang.Dictionary or Lang.String or PersistedContent.Iterator or Null) as Void {
        if (code == 200 && data instanceof Lang.Dictionary) {
            var body = data as Lang.Dictionary;
            var sy = body["symbol"];
            var price = MetalsLib.toFloat(body["price"]);
            if (sy instanceof Lang.String && price > 0.0) {
                mPrices[sy as Lang.String] = price;
                mHits += 1;
            }
        }
        nextMetal();
    }
}
