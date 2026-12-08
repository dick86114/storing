import Testing
@testable import QiankunjieCore

struct HTMLEntityDecoderTests {
    @Test func 解码常见命名与数字实体() {
        #expect("Orca &amp; T3 Code".decodingHTMLEntities == "Orca & T3 Code")
        #expect("&quot;Hello&quot; &#39;World&#x27;".decodingHTMLEntities == "\"Hello\" 'World'")
        #expect("&lt;tag&gt;&nbsp;&mdash;&ndash;&hellip;".decodingHTMLEntities == "<tag> —–…")
        #expect("A &middot; B &copy; &reg; &trade;".decodingHTMLEntities == "A · B © ® ™")
        #expect("&#65;&#x42;".decodingHTMLEntities == "AB")
    }

    @Test func 单遍解码不会二次展开并保留无效实体() {
        #expect("&amp;lt;script&amp;gt;".decodingHTMLEntities == "&lt;script&gt;")
        #expect("keep &foo and &amp; and &#99999999; and &;".decodingHTMLEntities == "keep &foo and & and &#99999999; and &;")
        #expect("plain title".decodingHTMLEntities == "plain title")
    }

    @Test func 文章模型提供解码后的标题() {
        let card = ArticleCard(id: 1, title: "Orca &amp; T3 Code")
        let detail = ArticleDetail(id: 1, title: "A &quot;B&quot;")
        #expect(card.decodedTitle == "Orca & T3 Code")
        #expect(detail.decodedTitle == "A \"B\"")
    }
}
