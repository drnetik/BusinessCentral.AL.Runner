//! A page control over a FlowField whose source table the session's permission sets cannot read is not on the page (ADR-062
//! stage 2; corpus:"LT Y24 Perm Reads" Y24_P15_FlowFieldsNothingOnSource `testpage_field`: with rows in
//! the source table, `Card.SumCtl.Value()` raises "The field with ID = n is not found on the page.", code TestFieldNotFound; with
//! the table readable the value is there).

use super::*;
use al_builtins::page_op::PageMethod;

impl Session {
    /// The FlowFields the page calculates for its row: those its controls show.
    pub(super) fn shown_flowfields(&mut self, st: &St) -> Result<Vec<usize>, Signal> {
        let engine = self.engine();
        let rec = self.page_rec(st);
        let table = rec.borrow().table as usize;
        let Some(def) = engine.program.objects[table].table.as_ref() else {
            return Ok(Vec::new());
        };
        // A card opened for viewing does not calculate a FlowField whose control says `Visible = false`
        // (corpus:"LT CC Page Leads"/FlowField_VisibleFalse_OnOpenView, FlowField_VisibleFalse_OnOpenView: `hidden=0`). Other page types and
        // open modes are not pinned (docs/probes-needed.md): they keep calculating it, as before, because refusing them loses
        // a baseline case (corpus:"SPVP Tests"/PrecompiledHostPartSubPageViewSortsTheRows, a Base Application part with a hidden FlowField)
        // and the Microsoft pages that hide one.
        let hidden = |c: &ir::Control| matches!(c.prop("visible"), Some(ir::PropVal::Lit(v)) if v.trim().eq_ignore_ascii_case("false"));
        let view_card = st.borrow().mode == PageMode::View
            && self.engine.object_facts[st.borrow().object as usize].page_type == Some(al_ir::PageType::Card);
        let mut positions = Vec::new();
        for c in &page_of(&engine, st).controls {
            let ir::Binding::Field(p) = c.binding else { continue };
            if def.fields[p].calc.is_none() {
                continue;
            }
            if view_card && hidden(c) {
                continue;
            }
            positions.push(p);
        }
        self.leave_off_denied_flowfields(st, &rec, table, positions)
    }

    /// Runs `f`, page trigger or event `name` of `st`; the current-record ones are noted for `recalculate_shown_flowfields`.
    pub(super) fn on_current_row<T>(&mut self, st: &St, name: &str, f: impl FnOnce(&mut Self) -> T) -> T {
        if !matches!(name, "onaftergetcurrrecord" | "onaftergetcurrrecordevent") {
            return f(self);
        }
        let outer = self.current_row_page.replace(st.clone());
        let r = f(self);
        self.current_row_page = outer;
        r
    }

    /// Code of the current-record trigger or its event read a row into the page's own Rec: the page's FlowFields are calculated
    /// again. BC shows them on the Customer Card, where the Base Application's subscriber to OnAfterGetCurrRecordEvent calls
    /// `Rec.Find()` (codeunit "Data Migration Notifier"; tests/nup/page-flowfields-after-find). The same read in the trigger
    /// itself is not measured.
    pub(crate) fn recalculate_shown_flowfields(&mut self, rec: &Rec) -> Result<(), Signal> {
        let Some(st) = self.current_row_page.clone() else {
            return Ok(());
        };
        if rec.borrow().temporary || !self.has_source(&st) || !Rc::ptr_eq(&self.page_rec(&st), rec) {
            return Ok(());
        }
        let positions = self.shown_flowfields(&st)?;
        if positions.is_empty() {
            return Ok(());
        }
        self.page_calc_fields(rec, &positions)
    }

    /// Of the FlowField `positions` the page shows, those the session may calculate; the others (a certain denial of
    /// the source table, which has rows) are noted in the page state, and their controls are off the page. Any other
    /// outcome of the permission check (a shape that is not pinned) refuses.
    pub(super) fn leave_off_denied_flowfields(
        &mut self,
        st: &St,
        _rec: &Rec,
        table: usize,
        mut positions: Vec<usize>,
    ) -> Result<Vec<usize>, Signal> {
        positions.sort_unstable();
        positions.dedup();
        st.borrow_mut().hidden_flowfields.clear();
        if self.permissions.is_none() {
            return Ok(positions);
        }
        let engine = self.engine();
        let Some(def) = engine.program.objects[table].table.as_ref() else {
            return Ok(positions);
        };
        let mut kept = Vec::new();
        for p in positions {
            let Some(calc) = def.fields[p].calc.as_ref() else {
                kept.push(p);
                continue;
            };
            if self.permission_flowfield_off_page(calc.table)? {
                st.borrow_mut().hidden_flowfields.push(p);
            } else {
                kept.push(p);
            }
        }
        Ok(kept)
    }

    /// Whether control `idx` shows a FlowField the session cannot read (see [`Self::leave_off_denied_flowfields`]).
    pub(super) fn flowfield_hidden(&self, st: &St, idx: usize) -> bool {
        let hidden = &st.borrow().hidden_flowfields;
        if hidden.is_empty() {
            return false;
        }
        let engine = self.engine();
        matches!(page_of(&engine, st).controls[idx].binding, ir::Binding::Field(p) if hidden.contains(&p))
    }

    /// The checks before a TestPage call of `m` on control `idx`: the application areas, and the FlowField controls left off the
    /// page, which answer only `Value` (Y24_P15 `testpage_field`) and `Visible` (corpus:"LT Y84 Perm Abp" Y84_Abp_FlowFieldControl); any other method of such a control is not pinned and refuses.
    pub(super) fn check_removed_pinned(&self, st: &St, idx: usize, m: PageMethod) -> Result<(), Signal> {
        self.check_areas_pinned(st, idx)?;
        if !matches!(m, PageMethod::Value | PageMethod::Visible) && self.flowfield_hidden(st, idx) {
            return unsupported(format!(
                "TestPage.{}() of a control over a FlowField the session cannot read, which is not on the page (only Value and Visible are pinned)",
                m.name()
            ));
        }
        Ok(())
    }
}
