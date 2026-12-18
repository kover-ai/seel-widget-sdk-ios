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

    public static func request(subtotal: Double = bagSubtotal) throws -> QuotesRequest {
        let json = """
        {"type":"seel-wfp","cart_id":"torrid_demo_cart","session_id":"torrid_demo_session",
         "merchant_id":"torrid_demo_merchant","device_id":"torrid_demo_device","device_category":"mobile",
         "device_platform":"iOS","is_default_on":false,
         "line_items":[{"line_item_id":"1","product_id":"p1","variant_id":"v1","product_title":"Demo item",
          "variant_title":"Demo item","price":\(subtotal),"quantity":1,"currency":"USD","sales_tax":0,
          "requires_shipping":true,"final_price":\(subtotal),"is_final_sale":false,"allocated_discounts":0,
          "condition":"new","category_1":"Apparel","category_2":"Dresses","image_urls":[],
          "shipping_origin":{"country":"US"}}],
         "shipping_address":{"address_1":"1 Main St","city":"Boston","state":"MA","zipcode":"02215","country":"US"},
         "customer":{"customer_id":"1","first_name":"Demo","last_name":"Shopper","email":"demo@example.com"}}
        """
        return try JSONDecoder().decode(QuotesRequest.self, from: Data(json.utf8))
    }
}
