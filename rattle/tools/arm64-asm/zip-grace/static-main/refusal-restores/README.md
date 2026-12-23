# Saved return words on the first map refusal

The proof connects the two actual paired restore instructions at
0x410bf0 and 0x410b74 to their corresponding reached states along the
first ENOMEM path. Their saved link words are the certified continuation
after the call to make_room and the certified continuation of the
allocator helper. Both are checked against their actual frozen BL
instructions and the existing call-return model.

The launch theorem uses the existing launch and MapHeadroom premises
and preserves the original startup trap outcome. On an admitted first
map it supplies a reached trace and valid restore-word proof for each
of the two states returned by this particular refusal path. The route to
these instructions in later calls remains a separate proof obligation.

Run on a cluster CPU using the pinned tools. Use the complete work
directory from the first-refusal source replay as the first argument.
It contains both source/ and transport/.

    bash replay.sh /path/to/first-refusal-work /path/to/decompress

Both kernels accepted 16,159 items and all four named roots without
axioms. The ELF identity is the same as in the parent proof.
