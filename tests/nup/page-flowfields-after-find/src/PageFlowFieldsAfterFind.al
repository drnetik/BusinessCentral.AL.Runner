table 50820 "PFF Entry"
{
    fields
    {
        field(1; "Entry No."; Integer) { AutoIncrement = true; }
        field(2; "Account No."; Code[20]) { }
        field(3; Amount; Decimal) { }
    }
    keys { key(PK; "Entry No.") { } }
}

table 50821 "PFF Account"
{
    fields
    {
        field(1; "No."; Code[20]) { }
        field(2; Name; Text[50]) { }
        field(3; Balance; Decimal)
        {
            FieldClass = FlowField;
            CalcFormula = sum("PFF Entry".Amount where("Account No." = field("No.")));
        }
    }
    keys { key(PK; "No.") { } }
}

page 50820 "PFF Event Card"
{
    PageType = Card;
    SourceTable = "PFF Account";
    layout
    {
        area(Content)
        {
            field("No."; Rec."No.") { ApplicationArea = All; }
            field(Name; Rec.Name) { ApplicationArea = All; }
            field(Balance; Rec.Balance) { ApplicationArea = All; }
        }
    }
}

page 50821 "PFF Trigger Card"
{
    PageType = Card;
    SourceTable = "PFF Account";
    layout
    {
        area(Content)
        {
            field("No."; Rec."No.") { ApplicationArea = All; }
            field(Name; Rec.Name) { ApplicationArea = All; }
            field(Balance; Rec.Balance) { ApplicationArea = All; }
        }
    }

    trigger OnAfterGetCurrRecord()
    begin
        if Rec.Find() then;
    end;
}

tableextension 50820 "PFF Customer" extends Customer
{
    fields
    {
        field(50820; "PFF Balance"; Decimal)
        {
            FieldClass = FlowField;
            CalcFormula = sum("PFF Entry".Amount where("Account No." = field("No.")));
        }
    }
}

pageextension 50820 "PFF Customer Card" extends "Customer Card"
{
    layout
    {
        addlast(General)
        {
            field("PFF Balance"; Rec."PFF Balance") { ApplicationArea = All; }
        }
    }
    actions
    {
        addlast(Processing)
        {
            action("PFF Post")
            {
                ApplicationArea = All;

                trigger OnAction()
                var
                    Entry: Record "PFF Entry";
                begin
                    Entry."Account No." := Rec."No.";
                    Entry.Amount := 20;
                    Entry.Insert();
                    CurrPage.Update(false);
                end;
            }
        }
    }
}

codeunit 50820 "PFF Subscriber"
{
    [EventSubscriber(ObjectType::Page, Page::"PFF Event Card", OnAfterGetCurrRecordEvent, '', false, false)]
    local procedure FindAgain(var Rec: Record "PFF Account")
    begin
        if Rec.Find() then;
    end;
}

codeunit 50821 "PFF Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    [Test]
    procedure EventFindsRec_CardShowsFlowField()
    var
        Account: Record "PFF Account";
        Card: TestPage "PFF Event Card";
    begin
        AddAccount(Account, 'A', 100);
        AddAccount(Account, 'B', 7);
        Card.OpenView();
        Card.GoToKey('A');
        Card.Balance.AssertEquals(100);
        Card.Next();
        Card.Balance.AssertEquals(7);
    end;

    [Test]
    procedure TriggerFindsRec_CardShowsFlowField()
    var
        Account: Record "PFF Account";
        Card: TestPage "PFF Trigger Card";
    begin
        AddAccount(Account, 'C', 100);
        Card.OpenEdit();
        Card.GoToKey('C');
        Card.Balance.AssertEquals(100);
    end;

    // The Base Application's codeunit "Data Migration Notifier" calls Rec.Find()
    // in the event. BC 29 shows such an extension field.
    [Test]
    procedure CustomerCard_ShowsExtensionFlowField()
    var
        Customer: Record Customer;
        Card: TestPage "Customer Card";
    begin
        Customer."No." := 'PFF-1';
        Customer.Insert();
        AddEntry(Customer."No.", 100);
        Card.OpenView();
        Card.GoToRecord(Customer);
        Card."PFF Balance".AssertEquals(100);
        Card."PFF Post".Invoke();
        Card."PFF Balance".AssertEquals(120);
    end;

    local procedure AddAccount(var Account: Record "PFF Account"; No: Code[20]; Amount: Decimal)
    begin
        Account."No." := No;
        Account.Insert();
        AddEntry(No, Amount);
    end;

    local procedure AddEntry(No: Code[20]; Amount: Decimal)
    var
        Entry: Record "PFF Entry";
    begin
        Entry."Account No." := No;
        Entry.Amount := Amount;
        Entry.Insert();
    end;
}
