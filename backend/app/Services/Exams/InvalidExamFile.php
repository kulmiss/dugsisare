<?php

namespace App\Services\Exams;

use RuntimeException;

/** What is wrong with an exam file, in words the admin can act on. Nothing was saved. */
class InvalidExamFile extends RuntimeException
{
    /** @param list<string> $problems */
    public function __construct(public readonly array $problems)
    {
        parent::__construct(implode(' ', $problems));
    }
}
