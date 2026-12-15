classdef TestDaecInterop < matlab.unittest.TestCase
    %TESTDAECINTEROP  Round-trip tests for tse.daec.* (DataEcon interop).
    %
    %   The suite skips cleanly when the DataEcon MATLAB classes (DEDate /
    %   DAEC) are not on the path, so it stays green in CI without DataEcon.
    %   The date-layer checks here need only those classes -- not the native
    %   libdaec library -- because MIT<->DEDate is the identity on the raw
    %   (frequency, value) integers.

    methods (TestMethodSetup)
        function skipIfNoDaec(tc)
            if ~tse.daec.isavailable()
                tc.assumeFail('DataEcon MATLAB classes are not on the path; skipping interop tests.');
            end
        end
    end

    methods (Test)

        function date_identity_and_roundtrip(tc)
            cases = { ...
                tse.yy(2020); ...
                tse.MIT(tse.HalfYearly(6), 2020, 2); ...
                tse.qq(2020, 3); ...
                tse.mm(2020, 7); ...
                tse.MIT(tse.Weekly(7), 2021, 10); ...
                tse.day('2023-01-15'); ...
                tse.bday('2023-01-16'); ...
                tse.MIT(tse.Unit(), 42)};
            for i = 1:numel(cases)
                m = cases{i};
                d = tse.daec.to_date(m);
                tc.verifyClass(d, 'DEDate');
                % identity on the raw (frequency, value) integers
                tc.verifyEqual(double(d.frequency), double(m.frequency));
                tc.verifyEqual(int64(d.value), int64(m.value));
                % inverse round-trips exactly
                m2 = tse.daec.from_date(d);
                tc.verifyClass(m2, 'tse.MIT');
                tc.verifyTrue(m == m2);
            end
        end

        function date_endperiod_roundtrips(tc)
            % Non-default end periods are encoded in the frequency int, so
            % they must survive the identity mapping (and the DataEcon enum
            % aliasing of end-of-period variants).
            fs = { tse.Quarterly(1), 65; ...
                   tse.Quarterly(2), 66; ...
                   tse.HalfYearly(3), 131; ...
                   tse.Yearly(6),    262; ...
                   tse.Yearly(3),    259; ...
                   tse.Weekly(1),     17; ...
                   tse.Weekly(3),     19};
            for i = 1:size(fs, 1)
                F    = fs{i, 1};
                code = fs{i, 2};
                m    = tse.MIT(F, 2020, 2);
                tc.verifyEqual(double(m.frequency), double(code));
                d = tse.daec.to_date(m);
                tc.verifyEqual(double(d.frequency), double(code));
                m2 = tse.daec.from_date(d);
                tc.verifyTrue(m == m2);
                tc.verifyEqual(tse.frequencyof(m2).endPeriod, F.endPeriod);
            end
        end

        function to_date_rejects_non_mit(tc)
            tc.verifyError(@() tse.daec.to_date(42), 'tseries:noMatch');
        end

        function from_date_rejects_non_dedate(tc)
            tc.verifyError(@() tse.daec.from_date(42), 'tseries:noMatch');
        end

        % ---- ranges (object conversion; no native library needed) ----

        function range_roundtrip(tc)
            r  = tse.qq(2020, 1):tse.qq(2024, 4);
            ax = tse.daec.to_range(r);
            tc.verifyClass(ax, 'DEAxis');
            tc.verifyEqual(double(ax.length), double(length(r)));
            r2 = tse.daec.from_range(ax);
            tc.verifyClass(r2, 'tse.MITRange');
            tc.verifyTrue(first(r) == first(r2));
            tc.verifyTrue(last(r) == last(r2));
        end

        % ---- series (object conversion; no native library needed) ----

        function tseries_roundtrip_quarterly(tc)
            t  = tse.TSeries(tse.qq(2020, 1), (1:40)');
            s  = tse.daec.to_series(t);
            tc.verifyClass(s, 'DESeries');
            t2 = tse.daec.from_series(s);
            tc.verifyClass(t2, 'tse.TSeries');
            tc.verifyEqual(t2.values, t.values);
            tc.verifyTrue(t.firstdate == t2.firstdate);
        end

        function tseries_roundtrip_monthly(tc)
            t  = tse.TSeries(tse.mm(2010, 6), (1:60)');
            t2 = tse.daec.from_series(tse.daec.to_series(t));
            tc.verifyEqual(t2.values, t.values);
            tc.verifyTrue(t.firstdate == t2.firstdate);
        end

        function mvtseries_roundtrip(tc)
            t  = tse.MVTSeries(tse.qq(2020, 1), {'gdp','cpi','rate'}, ...
                               reshape(1:60, 20, 3));
            s  = tse.daec.to_series(t);
            tc.verifyClass(s, 'DESeries');
            t2 = tse.daec.from_series(s);
            tc.verifyClass(t2, 'tse.MVTSeries');
            tc.verifyEqual(t2.values, t.values);
            tc.verifyEqual(cellstr(t2.colnames), cellstr(t.colnames));
            tc.verifyTrue(t.firstdate == t2.firstdate);
        end

        function series_endperiod_roundtrip(tc)
            % A non-default end-period frequency must survive object
            % conversion (firstdate carries the encoded end period).
            t  = tse.TSeries(tse.MIT(tse.Quarterly(1), 2000, 1), (1:8)');
            t2 = tse.daec.from_series(tse.daec.to_series(t));
            tc.verifyClass(t2, 'tse.TSeries');
            tc.verifyTrue(t.firstdate == t2.firstdate);
            tc.verifyEqual(double(t2.firstdate.frequency), 65);
            tc.verifyEqual(t2.values, t.values);
        end

        function to_series_rejects_other(tc)
            tc.verifyError(@() tse.daec.to_series(42), 'tseries:noMatch');
        end

        function from_series_rejects_non_deseries(tc)
            tc.verifyError(@() tse.daec.from_series(42), 'tseries:noMatch');
        end

        function to_range_rejects_non_range(tc)
            tc.verifyError(@() tse.daec.to_range(42), 'tseries:noMatch');
        end

        function from_range_rejects_names_axis(tc)
            ax = DEAxis({'a','b','c'});   % a names axis, not a range axis
            tc.verifyError(@() tse.daec.from_range(ax), 'tseries:noMatch');
        end

        function db_helpers_reject_non_struct(tc)
            tc.verifyError(@() tse.daec.to_db(42),   'tseries:noMatch');
            tc.verifyError(@() tse.daec.from_db(42), 'tseries:noMatch');
        end

        % ---- files shared with DataEcon's own MATLAB code ----

        function string_arrays_cross_read_with_dataecon(tc)
            % Needs DataEcon's libdaec loaded (DAEC.load) and a DataEcon
            % matlab branch that stores string arrays (DAEC.pack_strings).
            tc.assumeTrue(DAEC.isloaded(), ...
                'DataEcon''s libdaec is not loaded (run DAEC.load first).');
            tc.assumeTrue(any(strcmp(methods('DAEC'), 'pack_strings')), ...
                'This DataEcon matlab branch cannot store string arrays.');
            f = [tempname '.daec'];
            tc.addTeardown(@() deleteIfExists(f));
            d = struct();
            d.col = ["a"; ""; "caf" + char(233)];
            d.row = ["x", "yy", "zzz"];
            d.mat = [char(8364), "b c"; "d", string(char([55357 56898]))];
            d.cube = reshape("s" + string(1:12), 2, 2, 3);

            % written by DataEcon, read here
            de = DEFile(f);
            de.truncate();
            de.write(d);
            de.close();
            got = tse.daec.readdb(f);
            for name = fieldnames(d)'
                tc.verifyEqual(got.(name{1}), d.(name{1}), name{1});
            end

            % written here, read by DataEcon
            tse.daec.writedb(f, d, 'append', false);
            de = DEFile(f);
            got = de.read();
            de.close();
            for name = fieldnames(d)'
                tc.verifyEqual(got.(name{1}), d.(name{1}), name{1});
            end
        end

        % ---- databases (in-memory struct conversion; no native library) ----

        function db_roundtrip(tc)
            d.gdp  = tse.TSeries(tse.qq(2020, 1), (1:10)');
            d.cpi  = tse.TSeries(tse.qq(2020, 1), (11:20)');
            d.mv   = tse.MVTSeries(tse.mm(2010, 1), {'a','b'}, reshape(1:24, 12, 2));
            d.note = 'a non-series field';

            daec_db = tse.daec.to_db(d);
            tc.verifyClass(daec_db.gdp, 'DESeries');
            tc.verifyClass(daec_db.mv, 'DESeries');
            tc.verifyEqual(daec_db.note, 'a non-series field');

            d2 = tse.daec.from_db(daec_db);
            tc.verifyClass(d2.gdp, 'tse.TSeries');
            tc.verifyClass(d2.mv, 'tse.MVTSeries');
            tc.verifyEqual(d2.gdp.values, d.gdp.values);
            tc.verifyEqual(d2.cpi.values, d.cpi.values);
            tc.verifyEqual(d2.mv.values, d.mv.values);
            tc.verifyEqual(cellstr(d2.mv.colnames), cellstr(d.mv.colnames));
            tc.verifyEqual(d2.note, 'a non-series field');
        end

    end
end

function deleteIfExists(f)
    if isfile(f)
        delete(f);
    end
end
