<?php

namespace App\Mail;

use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;

class DailySales extends Mailable
{
    public function __construct(public string $total, public int $count, public int $monthly, public int $season, public int $yearly) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: "Dugsi Sare sales: \${$this->total} from {$this->count} payment(s)");
    }

    public function content(): Content
    {
        return new Content(text: 'mail.daily-sales');
    }
}
