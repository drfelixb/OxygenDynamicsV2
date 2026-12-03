classdef testBOIBatchAllButtons < matlab.uitest.TestCase
    methods(Test)
        function testNumberedEditorAndButton(t)
            root=tempname;mkdir(root);t.addTeardown(@()rmdir(root,'s'));
            [raw,~]=makeBOIPairDepthMovies(root);
            b=createBOIBatch(table(string(fileparts(raw)),"001","1","2",'VariableNames',{'Paths','Mouse','SampleF','Pixelsize'}));
            out=fullfile(root,'results');mkdir(out);confirmations=0;opened=strings(0,1);
            % Finish the recording before injecting the error. The individual
            % recording export also calls the MAT writer used by the combined step.
            b=writeBOIBatchCSV(b,fullfile(root,'working.csv'));
            [plan,b]=prepareBOIBatchQueue(b,out);
            [b,outcome]=runBOIBatchQueue(b,plan);
            t.assertEqual(outcome.CompletedRowIDs,b.Rows.BatchRowID,outcome.Message);
            % Cancel the native pickers, and exercise the real callbacks without
            % opening an external file manager or spreadsheet application on the host.
            shims=fullfile(root,'dialogs');mkdir(shims);previous=pwd;t.addTeardown(@()cd(previous));cd(shims);
            writelines(["function p=uigetdir(varargin)";"p=0;";"end"],'uigetdir.m');
            writelines(["function [f,p]=uigetfile(varargin)";"f=0;p=0;";"end"],'uigetfile.m');
            tail="Last line of the complete error.";
            writer=fileread(which('saveStatsMATFile'));
            writelines(string(strrep(writer,'function saveStatsMATFile(','function nativeSaveStatsMATFile(')),'nativeSaveStatsMATFile.m');
            writelines(["function saveStatsMATFile(path,varargin)"; ...
                "if numel(varargin)<3,nativeSaveStatsMATFile(path,varargin{:});return;end"; ...
                "partial=1;save(path,'partial');"; ...
                "error('OxygenDynamics:TestExportFailure','%s\n%s',repmat('Save failed. ',1,24),'"+tail+"');"; ...
                "end"],'saveStatsMATFile.m');
            clear saveStatsMATFile;rehash;
            t.assertEqual(which('saveStatsMATFile'),fullfile(pwd,'saveStatsMATFile.m'));
            [fig,ui]=openBOIBatchEditor(b,@confirm,@openLocation);t.addTeardown(@()delete(fig));
            t.verifyEqual(string({ui.Sections.Title}),["1 Recordings","2 Run","3 Results"]);
            t.press(findobj(ui.Sections(1),'Text','Select all rows'));ui.SetOutputParent(out);
            t.press(ui.RunAllButton);
            r=ui.State().RunAllResult;t.assertNotEmpty(r,ui.Status.Text);
            t.assertEqual(r.Status,"export incomplete",r.Message);t.verifyEqual(r.Reused,b.Rows.BatchRowID);
            t.verifyTrue(contains(r.Message,tail));t.verifyTrue(contains(r.Message,'Choose Run all again'));
            partial=dir(fullfile(out,'Results *'));t.assertNumElements(partial,1);
            incomplete=dir(fullfile(partial.folder,partial.name,'INCOMPLETE*.txt'));t.assertNumElements(incomplete,1);
            t.verifyTrue(contains(fileread(fullfile(incomplete.folder,incomplete.name)),tail));
            t.verifyEmpty(dir(fullfile(incomplete.folder,'statistics','*','DataOutput.mat')));
            t.verifyEmpty(dir(fullfile(incomplete.folder,'statistics','*','*.partial.mat')));
            t.press(ui.ExportErrorButton);
            details=findall(groot,'Type','figure','Name','Export error');t.assertNumElements(details,1);
            message=strjoin(string(findobj(details,'-isa','matlab.ui.control.TextArea').Value),newline);
            t.verifyEqual(message,r.Message);t.press(findobj(details,'Text','Close'));
            pressNumberedButtons();
            t.verifyEqual(opened,r.Parent);t.verifyEqual(ui.CompactButton.Enable,matlab.lang.OnOffSwitchState.off);
            t.verifyEqual(ui.TraceTablesButton.Enable,matlab.lang.OnOffSwitchState.off);
            delete('saveStatsMATFile.m');clear saveStatsMATFile;rehash;
            t.press(ui.RunAllButton);
            r=ui.State().RunAllResult;t.assertNotEmpty(r,ui.Status.Text);
            t.assertEqual(r.Status,"finished",r.Message);t.verifyEqual(r.Reused,b.Rows.BatchRowID);
            t.verifyEqual(r.Compact,fullfile(r.Combined,"Compact workbook.xlsx"));
            t.verifyEqual(ui.ExportErrorButton.Visible,matlab.lang.OnOffSwitchState.off);
            saved=loadBOIBatchStatsResult(r.Combined);
            [inspector,windowUI]=openBOIWindowReview(saved.DataOutput);
            t.addTeardown(@()delete(inspector));t.verifyNotEmpty(windowUI.Windows.Data);
            pressNumberedButtons();
            t.verifyEqual(opened,[r.Parent;r.Compact;fullfile(r.Traces,"Pocket_and_nearby_tissue.xlsx");r.Parent]);
            t.press(ui.RunAllButton);again=ui.State().RunAllResult;
            t.verifyEqual(confirmations,3);t.verifyEqual([again.Combined again.Compact again.Traces],[r.Combined r.Compact r.Traces]);
            t.verifyTrue(isfile(fullfile(incomplete.folder,incomplete.name)));
            function pressNumberedButtons()
                t.press(ui.AddButton);t.press(ui.OpenButton);
                t.press(findobj(ui.Sections(1),'Text','Select all rows'));
                t.press(findobj(ui.Sections(2),'Text','Output folder…'));
                t.verifyEqual(ui.StopButton.Enable,matlab.lang.OnOffSwitchState.off);t.press(ui.StopButton);
                t.press(ui.CompactButton);t.press(ui.TraceTablesButton);t.press(ui.OutputFolderButton);
            end
            function ok=openLocation(path)
                opened(end+1,1)=string(path);ok=true;
            end
            function yes=confirm(plan)
                confirmations=confirmations+1;t.verifyEqual(plan.Counts.Run,0);t.verifyEqual(plan.Counts.Skipped,1);yes=true;
            end
        end
    end
end
