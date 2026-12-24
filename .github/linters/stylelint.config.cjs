module.exports = {
    files: ["**/*.{css,scss,sass}"],
    overrides: [
        {
            files: ["**/*.scss", "**/*.sass"],
            customSyntax: "postcss-scss",
        },
    ],
    rules: {
        "color-no-invalid-hex": true,
        "block-no-empty": true,
        "declaration-block-no-duplicate-properties": true,
        "property-no-unknown": true,
        "selector-type-no-unknown": true,
        "rule-empty-line-before": ["always", { "ignore": ["after-comment", "first-nested"] }]
    }
};
