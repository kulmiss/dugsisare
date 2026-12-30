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
1. The student picks a plan and types their wallet number (EVC Plus, ZAAD, SAHAL, WAAFI).
2. The server asks WaafiPay. The student gets a prompt on the phone and approves it with their PIN.
3. If WaafiPay says approved, Premium starts at once.
4. If there is no answer in time, the payment waits. The **webhook** (below) finishes it. If nothing comes in 24 hours, it is marked "not completed". You can also confirm a payment by hand in the admin (Payments → Confirm) after checking your WaafiPay statement.

Prices come from the admin (App settings). The server always charges its own price. The app only says which price it showed (`shown_price`): when that is not the price any more, nothing is charged and the app shows the new one.

## Webhook (recommended)
The webhook lets WaafiPay tell the server about payments that finished late.
1. Ask WaafiPay support to register this URL for your merchant account:
   `https://api.yourdomain.com/api/v1/webhooks/waafipay`
   (Their docs register webhooks with a `storeId` and `hppKey`; ask them which values apply to your account.)
2. They give you a webhook secret. Put it in `.env` as `WAAFI_WEBHOOK_SECRET=`.
3. The server checks the signature, the time (5 minutes), the amount, and ignores repeats.

## Open question for WaafiPay
Their public docs show no "check payment status" call for this type of payment (API_PURCHASE).
Ask support: *"Is there a status inquiry for API_PURCHASE by referenceId?"* If yes, it can be added to the hourly check.

## First real test
Set the monthly price to $0.10 in the admin, pay with your own wallet, check that Premium turns on in the app and the receipt shows, then set the price back to $1.
