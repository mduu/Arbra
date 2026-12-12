import Testing

@testable import FeatureAutomations

struct RunProgressTests {
    @Test func readsSessionAndResult() {
        var progress = RunProgress()
        progress.apply(#"{"type":"system","subtype":"init","session_id":"abc"}"#)
        progress.apply(#"{"type":"assistant","message":{}}"#)
        progress.apply(
            #"{"type":"result","subtype":"success","is_error":false,"result":"Two alerts, both known.","session_id":"abc"}"#
        )
        #expect(progress.session == "abc")
        #expect(progress.result == "Two alerts, both known.")
        #expect(progress.state == .done)
    }

    @Test func limitAndErrors() {
        var limited = RunProgress()
        limited.apply(#"{"type":"rate_limit_event","rate_limit_info":{"status":"rejected"}}"#)
        #expect(limited.state == .limited)
        var failed = RunProgress()
        failed.apply(#"{"type":"result","is_error":true,"result":"Boom"}"#)
        #expect(failed.state == .failed)
        var silent = RunProgress()
        silent.apply("not json")
        #expect(silent.state == .failed)
    }
}
