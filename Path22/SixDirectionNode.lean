import Path22.Data

namespace Path22.SixDirectionNode

/-- One local cell of the frozen six-direction descendant. -/
structure State where
  north : Bool
  east : Bool
  south : Bool
  west : Bool
  posZ : Bool
  negZ : Bool
  deriving DecidableEq, Repr

def empty : State := ⟨false, false, false, false, false, false⟩
def northSouth : State := ⟨true, false, true, false, false, false⟩
def eastWest : State := ⟨false, true, false, true, false, false⟩
def depthPair : State := ⟨false, false, false, false, true, true⟩
def saturated : State := ⟨true, true, true, true, true, true⟩

/-- The exact local interaction relation used by the frozen descendant. -/
def interact (state : State) : State :=
  if state = saturated then empty
  else if state = northSouth then eastWest
  else if state = eastWest then depthPair
  else if state = depthPair then northSouth
  else state

theorem northSouth_to_eastWest : interact northSouth = eastWest := by
  decide

theorem eastWest_to_depthPair : interact eastWest = depthPair := by
  decide

theorem depthPair_to_northSouth : interact depthPair = northSouth := by
  decide

theorem saturated_to_empty : interact saturated = empty := by
  decide

theorem identity_unless_exceptional (state : State)
    (hfull : state ≠ saturated) (hns : state ≠ northSouth)
    (hew : state ≠ eastWest) (hz : state ≠ depthPair) :
    interact state = state := by
  simp [interact, hfull, hns, hew, hz]

def bools : List Bool := [false, true]

/-- The complete local table, written without an external finite-type library. -/
def allStates : List State :=
  bools.flatMap fun north =>
  bools.flatMap fun east =>
  bools.flatMap fun south =>
  bools.flatMap fun west =>
  bools.flatMap fun posZ =>
  bools.map fun negZ => ⟨north, east, south, west, posZ, negZ⟩

theorem allStates_complete (state : State) : state ∈ allStates := by
  rcases state with ⟨north, east, south, west, posZ, negZ⟩
  cases north <;> cases east <;> cases south <;> cases west <;>
    cases posZ <;> cases negZ <;> decide

theorem allStates_nodup : allStates.Nodup := by
  decide

theorem state_count : allStates.length = 64 := by
  decide

theorem changed_state_count :
    (allStates.filter fun state => interact state ≠ state).length = 4 := by
  decide

theorem identity_state_count :
    (allStates.filter fun state => interact state = state).length = 60 := by
  decide

def cleanDepth (pos neg : Bool) : State :=
  ⟨false, false, false, false, pos, neg⟩

def anyContinuation (state : State) : Bool :=
  state.north || state.east || state.south || state.west || state.posZ || state.negZ

def planarOutput (state : State) : Bool :=
  state.north || state.east || state.south || state.west

def depthOutput (state : State) : Bool :=
  state.posZ || state.negZ

theorem clean_depth_continuation_is_or (pos neg : Bool) :
    anyContinuation (interact (cleanDepth pos neg)) = (pos || neg) := by
  cases pos <;> cases neg <;> decide

theorem clean_depth_fusion_is_and (pos neg : Bool) :
    planarOutput (interact (cleanDepth pos neg)) = (pos && neg) := by
  cases pos <;> cases neg <;> decide

theorem clean_depth_remnant_is_xor (pos neg : Bool) :
    depthOutput (interact (cleanDepth pos neg)) = (pos != neg) := by
  cases pos <;> cases neg <;> decide

def mirrorZ (state : State) : State :=
  { state with posZ := state.negZ, negZ := state.posZ }

def connected (state : State) : Bool := state.posZ && state.negZ
def unpaired (state : State) : Bool := state.posZ != state.negZ

theorem interact_mirrorZ (state : State) :
    interact (mirrorZ state) = mirrorZ (interact state) := by
  rcases state with ⟨north, east, south, west, posZ, negZ⟩
  cases north <;> cases east <;> cases south <;> cases west <;>
    cases posZ <;> cases negZ <;> decide

theorem connected_mirror_invariant (state : State) :
    connected (mirrorZ state) = connected state := by
  rcases state with ⟨north, east, south, west, posZ, negZ⟩
  cases posZ <;> cases negZ <;> rfl

theorem unpaired_mirror_invariant (state : State) :
    unpaired (mirrorZ state) = unpaired state := by
  rcases state with ⟨north, east, south, west, posZ, negZ⟩
  cases posZ <;> cases negZ <;> rfl

/-- The interaction portion of a plane update is one pointwise local law. -/
def interactPlane {n : Nat} (plane : Fin n → State) : Fin n → State :=
  fun index => interact (plane index)

theorem interactPlane_apply {n : Nat} (plane : Fin n → State) (index : Fin n) :
    interactPlane plane index = interact (plane index) := by
  rfl

/-- The row count of a naive global table before applying the local law. -/
def naiveGlobalTableRows (sites : Nat) : Nat := allStates.length ^ sites

theorem naive_global_table_rows (sites : Nat) :
    naiveGlobalTableRows sites = 64 ^ sites := by
  rw [naiveGlobalTableRows, state_count]

/-- A naive 160 by 90 global table has `64^14400` possible input planes. -/
theorem global_plane_state_count :
    naiveGlobalTableRows 14400 = 64 ^ 14400 := by
  exact naive_global_table_rows 14400

end Path22.SixDirectionNode
