import Foundation
import SeelWidget

public enum TorridFixtures {

    public static let bagSubtotal: Double = 211.87

    public static let quoteJSON = """
    {"quote_id":"q_torrid_demo","type":"seel-wfp","price":1.98,"currency":"USD","status":"accepted",
     "extra_info":{"widget_title":"Worry-Free Purchase®",
      "widget_disclaimer":"Available only when all items ship to your home.",
      "display_widget_text":["Free returns\\nTorrid's $6.00 return fee is waived.","30 extra days to return\\n90-day return window, instead of the standard 60 days.","Shipping mishaps (lost, stolen, and damaged packages)\\nCovers a refund or free reship."],
      "coverage_details_text":["Covers shipping mishaps (lost, stolen, and damaged packages), free returns, and extended return windows."]}}
    """

    public static func quote() throws -> QuotesResponse {
        try JSONDecoder().decode(QuotesResponse.self, from: Data(quoteJSON.utf8))
    }

    public static func mixedCartReason(productName: String) -> String {
        "\(productName) is only available when all items ship to your home."
    }
}
