import Toybox.Background;
import Toybox.Communications;
import Toybox.PersistedContent;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// 后台专用抓取：金/银/铜/铂/钯（gold-api.com，免 API Key）+ 美元兑人民币汇率
// 串行链式请求，完成后写缓存并退出后台进程
(:background)
class MetalsApi {

    private var mPrices as Lang.Dictionary = {};
    private var mFx as Lang.Float = 0.0;
    private var mHits as Lang.Number = 0;
    private var mNext as Lang.Number = 0;

    public function initialize() {
    }

    public function fetch() as Void {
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
            System.println("bg request failed: " + e.toString());
            Background.exit(null);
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
        if (mHits > 0) {
            PriceStore.commit(mPrices, mFx, Time.now().value());
        }
        Background.exit(null);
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
