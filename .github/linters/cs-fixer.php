<?php
return PhpCsFixer\Config::create()
    ->setRiskyAllowed(true)
    ->setRules([
        '@PSR1' => true,
        '@PSR2' => true,
        '@Symfony' => true,
	    'align_multiline_comment' => true,
        'array_syntax' => [
            'syntax' => 'short',
        ],
        'cast_spaces' => ['space' =>'single'],
        'concat_space' => ['spacing' => 'one'],
        'combine_consecutive_issets' => true,
        'combine_consecutive_unsets' => true,
        'compact_nullable_typehint' => true,
        'dir_constant' => true,
        'declare_equal_normalize' => ['space' => 'single'],
        'single_line_comment_style' => true,
        'header_comment' => [
	        'header' => '',
	    ],
        'is_null' => true,
        'mb_str_functions' => true,
        'native_function_casing' => true,
        'no_blank_lines_after_class_opening' => true,
        'no_blank_lines_after_phpdoc' => true,
        'no_extra_blank_lines' => [
            'tokens' => [
                'return', 'extra'
            ]
        ],
        'no_empty_comment' => true,
        'no_empty_phpdoc' => true,
        'no_empty_statement' => true,
        'no_leading_namespace_whitespace' => true,
        'no_singleline_whitespace_before_semicolons' => true,
        'no_useless_else' => true,
        'no_useless_return' => true,
        'no_whitespace_in_blank_line' => true,
        'normalize_index_brace' => true,
        'no_null_property_initialization' => true,
        'no_unreachable_default_argument_value' => true,
        'no_short_echo_tag' => true,
        'no_trailing_whitespace' => true,
        'no_unused_imports' => true,
        'ordered_class_elements' => true,
        'ordered_imports' => [
            'sortAlgorithm' => 'length',
        ],
        'phpdoc_no_empty_return' => false,
        'php_unit_test_class_requires_covers' => true,
        'phpdoc_order' => true,
	    'protected_to_private' => true,
	    'self_accessor' => true,
        'single_quote' => true,
        'space_after_semicolon' => true,
        'whitespace_after_comma_in_array' => true,
        'random_api_migration' => [
            'replacements' => [
                'getrandmax' => 'mt_getrandmax',
                'rand' => 'mt_rand',
                'srand' => 'mt_srand',
            ],
        ],
    ])
    ->setFinder(
        PhpCsFixer\Finder::create()
            ->exclude('vendor')
            ->in(__DIR__)
    );
