# WaafiPay setup

## Keys (server only)
From your WaafiPay merchant account you get: Merchant UID, API User ID and API Key.
Put them **only** in the server `.env` (never in git, the app, or chat):
```
WAAFI_URL=https://api.waafipay.net/asm
WAAFI_MERCHANT_UID=       # from WaafiPay
WAAFI_API_USER_ID=        # from WaafiPay
WAAFI_API_KEY=            # from WaafiPay
WAAFI_TIMEOUT=90
```
For testing, use `WAAFI_URL=https://sandbox.waafipay.com/asm` with sandbox keys.

## How a payment works
1. The student picks a plan, taps Pay and types their wallet number in the dialog (EVC Plus, ZAAD, SAHAL, WAAFI). After a payment that worked, the app remembers the number on that phone until sign-out.
2. The server asks WaafiPay. The student gets a prompt on the phone and approves it with their PIN.
3. If WaafiPay says approved, Premium starts at once.
4. If WaafiPay refuses, or gives no answer within 90 seconds, the payment ends and the app says it was not completed. Nothing stays waiting.
5. A payment with no answer shows as **No answer** in the admin (Payments). The money may still have been taken, so look for it in your WaafiPay account. If it is there, press **Confirm by hand** and the student gets Premium.

After a payment with no answer the student can pay again at once. If both were paid, refund one in your WaafiPay account. While a payment is still running, a second one is refused, so a double tap never charges twice.

Prices come from the admin (App settings). The server always charges its own price. The app only says which price it showed (`shown_price`): when that is not the price any more, nothing is charged and the app shows the new one.

## Webhook (optional)
Payments work without it. If it is set up, WaafiPay can tell the server about payments that finished late, and Premium then turns on by itself.
1. Ask WaafiPay support to register this URL for your merchant account:
   `https://api.yourdomain.com/api/v1/webhooks/waafipay`
   (Their docs register webhooks with a `storeId` and `hppKey`; ask them which values apply to your account.)
2. They give you a webhook secret. Put it in `.env` as `WAAFI_WEBHOOK_SECRET=`.
3. The server checks the signature, the time (5 minutes), the amount, and ignores repeats.

## Open question for WaafiPay
Their public docs show no "check payment status" call for this type of payment (API_PURCHASE).
Ask support: *"Is there a status inquiry for API_PURCHASE by referenceId?"* If yes, it can be used to check payments with no answer.

## First real test
Set the monthly price to $0.10 in the admin, pay with your own wallet, check that Premium turns on in the app and the receipt shows, then set the price back to $1.
