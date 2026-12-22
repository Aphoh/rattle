# SPDX-License-Identifier: Apache-2.0
"""Print the input declarations and realized types for optimized Bits::fill_last."""
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text()


def insert_before(anchor, instrumentation):
    global text
    if text.count(anchor) != 1:
        raise ValueError(anchor)
    text = text.replace(anchor, instrumentation + anchor)


insert_before(
    "        items.insert(decl.id, &decl.declaration.get());",
    """        let n = decl.id.to_bits();
        if n == 12548982134352355867 || n == 12759133523821173070 || n == 6131031293254680128
            || n == 13068910171434477845 || n == 11580072160094164706 || n == 17991486991580700496
            || n == 9170520492979491060 {
            println!("zip fill-last definition {n} {} {:?}", decl.name.as_str(), decl.declaration.get());
        }
""",
)
insert_before(
    "            let seen = cx.table_list.len();",
    """            if name == "common::bits::impl-Bits::fill_last" {
                let mut probe = Types::new(&items);
                let type_env = probe.instantiate(&f.generics, &[])
                    .map_err(|e| format!("zip fill-last instantiate: {e:?}"))?;
                let params: Vec<Ty> = f.parameters.clone().collect();
                let selected = [("Bits", f.result), ("Slice", params[1])];
                for (label, ty) in selected {
                    let actual = resolve(&type_env, ty)?;
                    let layout = probe.layout(actual).map_err(|e| format!("zip fill-last layout: {e:?}"))?;
                    let shape = probe.try_shape(actual).ok_or_else(|| "missing zip fill-last shape".to_string())?;
                    let fields = shape.field_count(0).ok_or_else(|| "missing zip fill-last fields".to_string())?;
                    println!("zip fill-last layout {label} {} {} {fields}", layout.size(), layout.align());
                    for n in 0..fields {
                        let (offset, _) = shape.field(0, n).ok_or_else(|| "missing zip fill-last field".to_string())?;
                        println!("zip fill-last field {label} {n} {offset}");
                    }
                }
            }
""",
)
path.write_text(text)
