-- SPDX-License-Identifier: Apache-2.0
import X86User.Linux.Kernel
import Lean.Data.Json

/-!
This replays the system calls of a real kernel through the Lean twin of the kernel model. For each
call it says whether the model permits what the kernel did.

The model itself decides. This file only answers the requests of the model. It gives the reply that
was observed, the memory that was observed before the call, and each choice in turn.

Run it from `x86-model/x86-user/lean`, after `lake build`:

    lake env lean --run Judge.lean calls.jsonl verdicts.jsonl
-/

open Lean X86 X86.User X86.User.Linux

namespace Judge

def page : Nat := 4096

/-- The probe puts all its data here. The pages of the second range are read-only. -/
def arena : Nat × Nat := (0x20000000, 0x40000)

def readOnly : Nat × Nat := (0x20100000, 0x10000)

/-! ## One observed call -/

structure Observed where
  case : String
  run : Nat
  seq : Nat
  call : Sysno
  args : List U64
  result : Nat
  pid : Nat
  fill : Nat
  /-- Bytes that differ from the fill before the call. -/
  pre : Std.HashMap Nat Nat
  /-- Bytes that the call changed, with their new values. -/
  post : Std.HashMap Nat Nat

def Observed.error (o : Observed) : Option Nat :=
  if 2 ^ 64 - 4095 ≤ o.result then some (2 ^ 64 - o.result) else none

def inRange (r : Nat × Nat) (a : Nat) : Bool := r.1 ≤ a && a < r.1 + r.2

def Observed.before (o : Observed) (va : Nat) : Nat :=
  if inRange arena va then o.pre.getD va o.fill
  else if inRange readOnly va then o.fill
  else 0

def Observed.after (o : Observed) (va : Nat) : Nat :=
  match o.post.get? va with
  | some b => b
  | none => o.before va

/-! ## The state that a call starts from -/

def arenaPages : Nat := arena.2 / page

def initialPages : PageMap :=
  .ofFn fun p =>
    if inRange arena (p * page) then some ⟨p - arena.1 / page, true, true, false, .normal⟩
    else if inRange readOnly (p * page) then
      some ⟨arenaPages + (p - readOnly.1 / page), true, false, false, .normal⟩
    else none

/-- The descriptors 0, 1 and 2 are open. The launch is loose, as the theorem asks. -/
def initialState (taskPages pid : Nat) : State :=
  let boot : Boot :=
    { Settings.usual 255 with
      la57 := false, taskPages, vdsoFile := none, xfeatures := 0#64, fsgsbase := false }
  let top := 0x7ffffff00000 / page
  { pages := initialPages, maybeMapped := [], runEnds := [], remapping := [], expectedFaults := []
    borrowed := .const false, hasFreed := false
    rightsExact := .ofFn fun p => (initialPages.get p).isSome
    forkAdvice := .const ⟨false, false⟩, bss := []
    -- No frame is from the program file, so the arena is anonymous memory.
    nextFrame := 1024, initialFrames := ⟨0, 0⟩
    immovable := [], sealed := .const false
    locked := .const false, locksNew := false
    files := [], nextMapping := 0, lastMapping := .const 0
    shared := .const false, pageCache := [], startBrk := 0x10000000, brk := 0x10000000
    stack :=
      { low := top - 32, top := top, seam := top, frames := []
        mmapBase := 0x7f0000000000 / page, legacyBase := TASK_UNMAPPED_BASE / page
        limit := Bits.ofNat 64 0x800000 }
    savedAuxv := [], futexQueue := [], piLocks := [], barriers := []
    waitingOnMany := [], touched := .const false, mapped := 0, resident := 0
    allocHistory := [], boot := boot
    actions := .const (.initial false), pending := [], timers := .const .once, spuriouslyWoken := []
    picked := none, wokenFor := [], halting := [], stopped := false
    unkillable := false, xsaveSize := 832, savedXsave := []
    pid := Bits.ofNat 64 pid, isRoot := true, threads := [0]
    tasks := [KernelTask.new 0 (Bits.ofNat 64 pid) 0#64 0#64]
    unborn := [], lastMasks := [], lastStacks := [], groupExit := none
    addingFilter := [], tileGrant := none, inVfork := false, madeBy := 0#64, unshared := 0#64
    firstThread := 0, parent := none, ending := [], wakeFirst := [], endsLate := false
    fds := some (.of (((Table.const .free).set 0 .live |>.set 1 .live |>.set 2 .live))
      (.of (.const ⟨none, none, some false⟩) 3))
    openFiles := .empty, lowestFds := false, fdLimit := none
    refusals := [EPERM], keepsIds := false, readings := []
    vdso := nowhere, vdsoEntries := [], interruptedVdso := [], seeds := []
    sharers := [], otherSpaces := [], rootStatus := none, family := .empty }

/-- It grants each request that fits the model, at any place. -/
def anyAllocator : Allocator :=
  { allows := fun _ _ _ => true, usual := usualPlace, demandPaged := false }

/-! ## Memory -/

structure Run where
  state : State
  /-- Bytes that the model stored, by physical address. -/
  stored : Std.HashMap Nat Nat := {}
  /-- Virtual ranges that the model stored to. -/
  written : List (Nat × Nat) := []
  /-- Buffers that are pinned for the reply, newest first. -/
  pins : List Buffer := []
  /-- The buffers that the model says the call fills, with the least number of bytes. -/
  promised : List (Nat × Nat) := []

structure Context where
  o : Observed
  /-- The arena page behind each frame as the call starts. -/
  frames : Std.HashMap Nat Nat
  first : State

def Context.of (o : Observed) (s : State) : Context :=
  let pages := (List.range arenaPages).map (· + arena.1 / page)
    ++ (List.range (readOnly.2 / page)).map (· + readOnly.1 / page)
  let frames := pages.foldl
    (fun m p => match s.pages.get p with
      | some u => m.insert u.frame p
      | none => m) {}
  ⟨o, frames, s⟩

def physical (s : State) (va : Nat) : Option Nat :=
  (s.pages.get (va / page)).map fun m => m.frame * page + va % page

def Context.read (c : Context) (r : Run) (va : Nat) : Nat :=
  match physical r.state va with
  | none => 0
  | some p =>
    match r.stored.get? p with
    | some b => b
    | none =>
      match c.frames.get? (p / page) with
      | some vp => c.o.before (vp * page + p % page)
      | none => 0

def Context.bytes (c : Context) (r : Run) (start size : Nat) : List Byte :=
  (List.range (min size 0x100000)).map fun k => Bits.ofNat 8 (c.read r (start + k))

def store (r : Run) (start : Nat) (bytes : List Byte) : Run :=
  let stored := bytes.zipIdx.foldl
    (fun m x => match physical r.state (start + x.2) with
      | some p => m.insert p x.1.toNat
      | none => m) r.stored
  { r with stored := stored, written := (start, bytes.length) :: r.written }

/-- The memory after the run is the observed memory. -/
def Context.sameMemory (c : Context) (r : Run) : Option Nat :=
  let touched := r.written.flatMap (fun w => (List.range w.2).map (· + w.1))
    ++ c.o.post.toList.map (·.1)
  let moved := c.frames.toList.flatMap fun x =>
    if (r.state.pages.get x.2).map (·.frame) == some x.1 then []
    else (List.range page).map (x.2 * page + ·)
  (touched ++ moved).find? fun va =>
    (inRange arena va || inRange readOnly va) && (physical r.state va).isSome
      && c.read r va != c.o.after va

/-! ## Choices -/

def candidates (o : Observed) : (q : KernelChoice) → List q.Ans
  | .chance _ => [false, true]
  | .errno usual others => o.error.toList ++ usual :: others
  | .anyErrno => o.error.toList ++ [EINVAL, ENOMEM]
  | .verdict hint _ _ =>
    let allows := if o.error.isNone then [o.result / page, hint, 0] else [hint, 0]
    let refusals := (o.error.toList ++ [ENOMEM]).map AllocVerdict.refuse
    -- A grant maps each page of the request. So an observed error is tried as a refusal first.
    if o.error.isNone then allows.map AllocVerdict.allow ++ refusals
    else refusals ++ allows.map AllocVerdict.allow
  | .upTo _ | .cpu _ | .index _ | .retries => [0]
  | .growth _ => [[]]
  | .uid => [0#32]
  | .faultCode _ => [0#64]
  | .bits w => [0#w]
  | .bytes n => [List.replicate n 0#8]

/-! ## The search for a path that gives what was observed -/

inductive End
  | value (v : Nat)
  | unmodelled
  | exited
  | stuck (why : String)

structure Search where
  steps : Nat := 0
  /-- Results that paths gave, other than a match. -/
  others : List Nat := []
  unmodelled : Bool := false
  exited : Bool := false
  /-- Buffers that had a reply which the model did not admit. -/
  rejected : List String := []
  stuck : List String := []
  /-- A byte that the model and the kernel disagree on, after a path with the right result. -/
  differs : Option (Nat × Nat × Nat) := none

abbrev S := StateM Search

def note (f : Search → Search) : S Unit := modify f

/-- Split a list into consecutive groups in all ways. -/
def groupings {α : Type} : List α → List (List (List α))
  | [] => [[]]
  | [a] => [[[a]]]
  | a :: rest =>
    let next := groupings rest
    next.map ([a] :: ·) ++ next.filterMap fun
      | g :: gs => some ((a :: g) :: gs)
      | [] => none

def product {α : Type} : List (List α) → List (List α)
  | [] => [[]]
  | xs :: rest =>
    let tails := product rest
    xs.flatMap fun x => tails.map (x :: ·)

/-- The lengths to try for one buffer: first those that show all that the call changed, smallest
first, and then the shorter ones. The first that the model admits is the least that it asks for. -/
def lengths (result changed total : Nat) : List Nat :=
  let guesses := [0, changed, total, result, result * 2, result * 4, result * 6, result * 8,
    result * 12, result * 16, result * 24, result + 1]
  let all := ((guesses.filter (· ≤ total)).mergeSort (· ≤ ·)).eraseDups
  all.filter (changed ≤ ·) ++ all.filter (· < changed)

/-- One more than the last byte of the group that the call changed. -/
def Context.changedLength (c : Context) (group : List Buffer) : Nat :=
  let places := group.flatMap fun b => (List.range (min b.size 0x100000)).map (b.start.toNat + ·)
  places.zipIdx.foldl (fun n x => if c.o.post.contains x.1 then x.2 + 1 else n) 0

def Context.groupBytes (c : Context) (group : List Buffer) (length : Nat) : List Byte :=
  let places := group.flatMap fun b => (List.range (min b.size 0x100000)).map (b.start.toNat + ·)
  (places.take length).map fun va => Bits.ofNat 8 (c.o.after va)

/-- The first `length` bytes of a group, as ranges. -/
def prefixRanges (length : Nat) : List Buffer → List (Nat × Nat)
  | [] => []
  | b :: rest =>
    if length == 0 then []
    else (b.start.toNat, min length b.size) :: prefixRanges (length - min length b.size) rest

/-- The reply that the model admits, with the smallest lengths, for one grouping of the pins. -/
def admitted (c : Context) (r : Run) (admit : SyscallReply → State → Option State)
    (groups : List (List Buffer)) : Option (SyscallReply × State × List (Nat × Nat)) :=
  let choices := groups.map fun g =>
    let total := (g.map (·.size)).sum
    (lengths c.o.result (c.changedLength g) total).map fun n => (g, n)
  let all := product choices
  if all.length > 20000 then none
  else all.findSome? fun picked =>
    let reply : SyscallReply :=
      ⟨Bits.ofNat 64 c.o.result, picked.map (fun x => c.groupBytes x.1 x.2), none⟩
    (admit reply r.state).map fun s =>
      (reply, s, picked.flatMap fun x => prefixRanges x.2 x.1)

def describe (c : Context) (pins : List Buffer) : String :=
  s!"result {c.o.result}, buffers " ++
    ", ".intercalate (pins.map fun b => s!"{b.start.toNat}+{b.size}")

mutual

partial def explore (c : Context) (p : KernelProg interface State U64) (r : Run) :
    S (Option Run) := do
  let s ← get
  if s.steps > 200000 then
    note fun s => { s with stuck := "too many steps" :: s.stuck }
    return none
  set { s with steps := s.steps + 1 }
  match p with
  | .ret v =>
    if v.toNat == c.o.result then
      match c.sameMemory r with
      | none => return some r
      | some va =>
        note fun s => { s with differs := some (va, c.read r va, c.o.after va) }
        return none
    else
      note fun s => { s with others := (s.others.insert v.toNat) }
      return none
  | .exit .unmodelled =>
    note fun s => { s with unmodelled := true }
    return none
  | .exit (.thread _) =>
    note fun s => { s with exited := true }
    return some r
  | .exit (.fail e) =>
    note fun s => { s with others := (s.others.insert (2 ^ 64 - e)) }
    return none
  | .ask q k => request c q k r

partial def anyOf {α : Type} (c : Context) (answers : List α)
    (k : α → KernelProg interface State U64) (r : Run) : S (Option Run) := do
  match answers with
  | [] => return none
  | a :: rest =>
    match ← explore c (k a) r with
    | some found => return some found
    | none => anyOf c rest k r

partial def request (c : Context) (q : KernelReq interface State)
    (k : q.Ans → KernelProg interface State U64) (r : Run) : S (Option Run) := do
  match q, k with
  | .choose y, k => anyOf c ((candidates c.o y).filter (KernelChoice.allows y)) k r
  | .getModify f, k => explore c (k r.state) { r with state := f r.state }
  | .scanNonzero f, k => explore c (k ()) { r with state := f (fun _ => false) r.state }
  | .pinRead b, k => explore c (k (c.bytes r b.start.toNat b.size)) r
  | .pin _, k => explore c (k ()) r
  | .pinLoose b, k =>
    if b.kind == .write then explore c (k []) { r with pins := b :: r.pins }
    else explore c (k (c.bytes r b.start.toNat b.size)) r
  | .unpin _, k => explore c (k ()) r
  | .peek b, k => explore c (k (some (c.bytes r b.start.toNat b.size), r.state)) r
  | .load a f, k =>
    let v := Bits.ofBytes 32 (c.bytes r a.toNat 4)
    explore c (k v) { r with state := f v r.state }
  | .store a bytes, k => explore c (k ()) (store r a.toNat bytes)
  | .rmw a f, k =>
    let old := Bits.ofBytes 32 (c.bytes r a.toNat 4)
    let new := f (old, r.state)
    let r' := store r a.toNat (new.1.toBytes)
    explore c (k (old, r.state)) { r' with state := new.2 }
  | .drain, k => explore c (k ()) r
  | .drainOther _, k => explore c (k ()) r
  | .flushCode _, k => explore c (k ()) r
  | .block ready, k =>
    if ready r.state then explore c (k ()) r
    else
      note fun s => { s with stuck := "the call waits" :: s.stuck }
      return none
  | .spawn _ admit _ _, k =>
    match admit 1 r.state with
    | some s => explore c (k true) { r with state := s }
    | none => explore c (k false) r
  | .fork _, k => explore c (k false) r
  | .exec _ _, _ =>
    note fun s => { s with stuck := "exec" :: s.stuck }
    return none
  | .notify _, k => explore c (k ()) r
  | .send _ f, k => explore c (k ()) { r with state := f r.state }
  | .receive q admit ready, k => receive c q admit ready k r

partial def receive (c : Context) : (q : Request) → (Request.Reply q → State → Option State) →
    (State → Bool) → (Option (Request.Reply q) → KernelProg interface State U64) → Run →
    S (Option Run)
  | .syscall _ _ _, admit, ready, k, r => do
    let pins := r.pins.reverse
    let r := { r with pins := [] }
    let shapes := if pins.length > 6 then [pins.map ([·]), [pins]] else groupings pins
    -- A buffer of no bytes, or an empty list of buffers, has no pin.
    let shapes := shapes.flatMap fun g => [g, g ++ [[]], [] :: g, g ++ [[], []]]
    let replies := shapes.filterMap (admitted c r admit)
    match replies with
    | [] =>
      note fun s => { s with rejected := (s.rejected.insert (describe c pins)) }
      if ready r.state then explore c (k none) r else return none
    | _ => answer c replies k r
  | .threadId, admit, _, k, r => one c admit k r (OrError.ok (Bits.ofNat 64 c.o.result))
  | .releaseMappings _, admit, _, k, r => one c admit k r ()
  | .syncAtExit, admit, _, k, r => one c admit k r ()
  | .abandon, admit, _, k, r => one c admit k r ()
  | .timeout _ _ _, admit, _, k, r => one c admit k r ()
  | .changed _ _, admit, _, k, r => one c admit k r ()
  | _, _, _, _, _ => do
    note fun s => { s with stuck := "a request that the judge does not serve" :: s.stuck }
    return none

partial def answer (c : Context)
    (replies : List (SyscallReply × State × List (Nat × Nat)))
    (k : Option SyscallReply → KernelProg interface State U64) (r : Run) : S (Option Run) := do
  match replies with
  | [] => return none
  | (reply, state, promised) :: rest =>
    match ← explore c (k (some reply))
        { r with state := state, promised := r.promised ++ promised } with
    | some found => return some found
    | none => answer c rest k r

partial def one {α : Type} (c : Context) (admit : α → State → Option State)
    (k : Option α → KernelProg interface State U64) (r : Run) (a : α) : S (Option Run) := do
  match admit a r.state with
  | some s => explore c (k (some a)) { r with state := s }
  | none =>
    note fun s => { s with rejected := "a reply without buffers" :: s.rejected }
    return none

end

/-! ## Input and output -/

def number (j : Json) (key : String) : Except String Nat := do
  (← j.getObjVal? key).getNat?

def bytes (j : Json) (key : String) : Except String (Std.HashMap Nat Nat) := do
  let runs ← (← j.getObjVal? key).getArr?
  runs.foldlM (init := {}) fun m run => do
    let pair ← run.getArr?
    let start ← (pair.getD 0 .null).getNat?
    let data ← (pair.getD 1 .null).getArr?
    (data.zipIdx).foldlM (init := m) fun m x => do
      return m.insert (start + x.2) (← x.1.getNat?)

def observed (j : Json) : Except String Observed := do
  let x86 ← number j "x86"
  let call ← match Sysno.decode x86 with
    | some call => pure call
    | none => .error s!"no call has the number {x86}"
  let args ← (← (← j.getObjVal? "args").getArr?).mapM Json.getNat?
  return {
    case := ← (← j.getObjVal? "case").getStr?
    run := ← number j "run"
    seq := ← number j "seq"
    call := call
    args := args.toList.map (Bits.ofNat 64)
    result := ← number j "result"
    pid := ← number j "pid"
    fill := ← number j "fill"
    pre := ← bytes j "pre"
    post := ← bytes j "post" }

/-- As a new program has them (`Exec/Load`), with the number and the arguments of the call. -/
def registers (o : Observed) : UserRegs :=
  let gpr := ([Gpr.rax, .rdi, .rsi, .rdx, .r10, .r8, .r9].zip
      (Bits.ofNat 64 o.call.number :: o.args)).foldl (fun t x => t.set x.1 x.2)
    ((Table.const 0#64).set .rsp (Bits.ofNat 64 (0x7ffffff00000 - 256)))
  { gpr := gpr, rip := 0x400000#64, flags := .ofBits 0#64, systemFlags := .ofBits X86_EFLAGS_IF
    cs := .flatCode64 (.ofBits USER_CS) ring3, ss := .flatData (.ofBits USER_DS) ring3
    es := .null ring0, ds := .null ring0, fs := .null ring0, gs := .null ring0
    vec := .const 0#512, mask := .const 0#64, x87 := .initial, mxcsr := .initial
    tiles := .initial, pkru := 0#32, ssp := 0#64 }

def judge (o : Observed) (start : State) : Json × State :=
  let c := Context.of o start
  let program := toWord (doSyscall anyAllocator Scope.alone 0 (registers o) o.call)
  let (found, s) := (explore c program { state := start }).run {}
  let head := [("case", Json.str o.case), ("run", toJson o.run), ("seq", toJson o.seq)]
  match found with
  | some r =>
    let verdict := if s.exited then "exits" else "permits"
    (Json.mkObj (head ++ [
      ("verdict", Json.str verdict),
      ("promised", Json.arr (r.promised.map fun x => Json.arr #[toJson x.1, toJson x.2]).toArray)]),
      r.state)
  | none =>
    let verdict :=
      if !s.rejected.isEmpty || s.differs.isSome then "forbids"
      else if s.unmodelled || !s.stuck.isEmpty then "no claim"
      else "forbids"
    let differs := match s.differs with
      | some (va, model, kernel) =>
        [("differs", Json.arr #[toJson va, toJson model, toJson kernel])]
      | none => []
    (Json.mkObj (head ++ differs ++ [
      ("verdict", Json.str verdict),
      ("unmodelled", Json.bool s.unmodelled),
      ("results", toJson (s.others.take 8)),
      ("rejected", toJson (s.rejected.take 4)),
      ("stuck", toJson (s.stuck.take 4))]),
      start)

end Judge

def main (args : List String) : IO UInt32 := do
  let [input, output, machine] := args
    | IO.eprintln "usage: Judge.lean calls.jsonl verdicts.jsonl a64|x64"; return 2
  -- `TASK_SIZE` in pages: 48 bits on AArch64, as `a64_boot` says, and a page less than 47 bits on x86-64.
  let taskPages := match machine with
    | "a64" => 2 ^ 36
    | _ => userPages - 1
  let lines := (← IO.FS.readFile input).splitOn "\n" |>.filter (!·.isEmpty)
  let out ← IO.FS.Handle.mk output .write
  let mut key := ("", 0)
  let mut state := Judge.initialState taskPages 1
  for line in lines do
    match Json.parse line >>= Judge.observed with
    | .error e =>
      IO.eprintln s!"bad line: {e}"
      return 1
    | .ok o =>
      if key != (o.case, o.run) then
        key := (o.case, o.run)
        state := Judge.initialState taskPages o.pid
      let (verdict, next) := Judge.judge o state
      state := next
      out.putStrLn verdict.compress
      out.flush
  return 0
