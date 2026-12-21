# SPDX-License-Identifier: Apache-2.0
"""Print the input declarations and realized types for optimized Table::new."""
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
        if n == 12275042036561578406 || n == 1259546118013088273 || n == 13001654867592262798 {
            println!("zip table definition {n} {} {:?}", decl.name.as_str(), decl.declaration.get());
        }
""",
)
insert_before(
    "            let seen = cx.table_list.len();",
    """            if name == "lean_inflate::table::impl-Table::new" {
                let mut probe = Types::new(&items);
                let type_env = probe.instantiate(&f.generics, &[])
                    .map_err(|e| format!("zip table instantiate: {e:?}"))?;
                let locals: Vec<Ty> = f.variables.clone().collect();
                let selected = [("Code", locals[5]), ("Entry", locals[6]), ("Table", f.result)];
                for (label, ty) in selected {
                    let actual = resolve(&type_env, ty)?;
                    let layout = probe.layout(actual).map_err(|e| format!("zip table layout: {e:?}"))?;
                    let shape = probe.try_shape(actual).ok_or_else(|| "missing zip table shape".to_string())?;
                    let fields = shape.field_count(0).ok_or_else(|| "missing zip table fields".to_string())?;
                    println!("zip table layout {label} {} {} {fields}", layout.size(), layout.align());
                    for n in 0..fields {
                        let (offset, _) = shape.field(0, n).ok_or_else(|| "missing zip table field".to_string())?;
                        println!("zip table field {label} {n} {offset}");
                    }
                }
            }
""",
)
path.write_text(text)
