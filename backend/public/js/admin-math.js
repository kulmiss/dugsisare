// Shows the formulas of exam questions (text between $ signs) in the admin.
window.dugsiMath = (el) => window.renderMathInElement?.(el, { delimiters: [{ left: '$', right: '$', display: false }], throwOnError: false });
