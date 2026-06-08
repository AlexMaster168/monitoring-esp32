import { useState } from 'react';
import { PageHeader, PageHeaderTitle } from '@src/components/PageHeader';
import { Card } from '@src/components/Card';
import { PageLayout } from '@src/layouts/PageLayout';
import { H1, H3 } from '@src/components/Text';
import { Button } from '@src/components/Button';
import { Icon } from '@iconify/react';
import { notification } from 'antd';

const ConfigurationsPage = () => {
  const [alertThreshold, setAlertThreshold] = useState(80);
  const [criticalThreshold, setCriticalThreshold] = useState(95);
  const [dataRetentionDays, setDataRetentionDays] = useState(90);
  const [measurementInterval, setMeasurementInterval] = useState(5);

  const handleSaveConfigurations = () => {
    notification.success({
      message: 'Configurations saved',
      description: 'System settings have been updated successfully',
    });
  };

  return (
    <PageLayout className="space-y-4">
      <PageHeader>
        <div>
          <PageHeaderTitle>
            <H1>System Configurations</H1>
          </PageHeaderTitle>
          <H3>Configure system-wide settings and thresholds</H3>
        </div>
      </PageHeader>

      <Card className="space-y-6">
        <div>
          <h3 className="mb-4 text-xl font-semibold">Alert Thresholds</h3>
          <div className="space-y-4">
            <div>
              <label className="mb-2 block text-sm font-medium">
                Warning Threshold (%)
              </label>
              <div className="flex items-center gap-4">
                <input
                  type="range"
                  min="0"
                  max="100"
                  value={alertThreshold}
                  onChange={e => setAlertThreshold(Number(e.target.value))}
                  className="flex-1"
                />
                <span className="w-12 text-right font-medium">{alertThreshold}%</span>
              </div>
              <p className="mt-1 text-xs text-gray-500">
                Trigger warning alerts when sensor values exceed this threshold
              </p>
            </div>

            <div>
              <label className="mb-2 block text-sm font-medium">
                Critical Threshold (%)
              </label>
              <div className="flex items-center gap-4">
                <input
                  type="range"
                  min="0"
                  max="100"
                  value={criticalThreshold}
                  onChange={e => setCriticalThreshold(Number(e.target.value))}
                  className="flex-1"
                />
                <span className="w-12 text-right font-medium">{criticalThreshold}%</span>
              </div>
              <p className="mt-1 text-xs text-gray-500">
                Trigger critical alerts when sensor values exceed this threshold
              </p>
            </div>
          </div>
        </div>

        <hr />

        <div>
          <h3 className="mb-4 text-xl font-semibold">Data Management</h3>
          <div className="space-y-4">
            <div>
              <label className="mb-2 block text-sm font-medium">
                Data Retention Period (days)
              </label>
              <input
                type="number"
                min="1"
                max="365"
                value={dataRetentionDays}
                onChange={e => setDataRetentionDays(Number(e.target.value))}
                className="block w-full rounded-md border border-gray-300 px-3 py-2"
              />
              <p className="mt-1 text-xs text-gray-500">
                Automatically delete sensor data older than this period
              </p>
            </div>

            <div>
              <label className="mb-2 block text-sm font-medium">
                Measurement Interval (seconds)
              </label>
              <input
                type="number"
                min="1"
                max="3600"
                value={measurementInterval}
                onChange={e => setMeasurementInterval(Number(e.target.value))}
                className="block w-full rounded-md border border-gray-300 px-3 py-2"
              />
              <p className="mt-1 text-xs text-gray-500">
                How often sensors should report measurements
              </p>
            </div>
          </div>
        </div>

        <hr />

        <div>
          <h3 className="mb-4 text-xl font-semibold">AI & Predictions</h3>
          <div className="space-y-4">
            <div className="flex items-center justify-between rounded-lg border border-gray-200 p-4">
              <div>
                <p className="font-medium">Anomaly Detection</p>
                <p className="text-sm text-gray-500">
                  Enable XGBoost-based anomaly detection for sensors
                </p>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked="true"
                data-state="checked"
                className="peer data-[state=checked]:bg-green-500 data-[state=unchecked]:bg-gray-300 inline-flex h-6 w-11 shrink-0 items-center rounded-full border-2 border-transparent transition-all"
              >
                <span className="block size-5 translate-x-5 rounded-full bg-white transition-transform" />
              </button>
            </div>

            <div className="flex items-center justify-between rounded-lg border border-gray-200 p-4">
              <div>
                <p className="font-medium">Time Series Forecasting</p>
                <p className="text-sm text-gray-500">
                  Enable neural network predictions for sensor trends
                </p>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked="true"
                data-state="checked"
                className="peer data-[state=checked]:bg-green-500 data-[state=unchecked]:bg-gray-300 inline-flex h-6 w-11 shrink-0 items-center rounded-full border-2 border-transparent transition-all"
              >
                <span className="block size-5 translate-x-5 rounded-full bg-white transition-transform" />
              </button>
            </div>

            <div className="flex items-center justify-between rounded-lg border border-gray-200 p-4">
              <div>
                <p className="font-medium">Rule-based Incident Classification</p>
                <p className="text-sm text-gray-500">
                  Enable lightweight LLM for smart incident messages
                </p>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked="true"
                data-state="checked"
                className="peer data-[state=checked]:bg-green-500 data-[state=unchecked]:bg-gray-300 inline-flex h-6 w-11 shrink-0 items-center rounded-full border-2 border-transparent transition-all"
              >
                <span className="block size-5 translate-x-5 rounded-full bg-white transition-transform" />
              </button>
            </div>
          </div>
        </div>

        <hr />

        <div className="flex justify-end gap-2">
          <Button variant="outline">Reset to Defaults</Button>
          <Button onClick={handleSaveConfigurations}>
            <Icon icon="lucide:save" className="mr-2 size-4" />
            Save Configurations
          </Button>
        </div>
      </Card>

      <Card className="space-y-4 bg-blue-50">
        <div className="flex gap-4">
          <Icon icon="lucide:info" className="size-6 text-blue-600" />
          <div>
            <h4 className="font-semibold text-blue-900">System Information</h4>
            <p className="text-sm text-blue-800">
              Current version: 1.0.0 | Last updated: {new Date().toLocaleDateString()} |
              Database size: ~{Math.floor(Math.random() * 500) + 100} MB
            </p>
          </div>
        </div>
      </Card>
    </PageLayout>
  );
};

export default ConfigurationsPage;
