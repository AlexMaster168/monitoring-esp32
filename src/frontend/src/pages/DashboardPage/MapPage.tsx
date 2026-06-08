import { useEffect, useState } from 'react';
import { useApi } from '@src/lib/api/ApiProvider';
import { Device } from '@src/lib/api/api.types';
import { Loader } from '@src/components/Loader';
import { PageHeader, PageHeaderTitle } from '@src/components/PageHeader';
import { Card } from '@src/components/Card';
import { PageLayout } from '@src/layouts/PageLayout';
import { H1, H3 } from '@src/components/Text';
import { Icon } from '@iconify/react';
import { cn } from '@src/lib/classnameUtils';

export const MapPage = () => {
  const api = useApi();
  const [devices, setDevices] = useState<Device[]>([]);
  const [isLoading, setIsLoading] = useState(false);

  useEffect(() => {
    const fetchDevices = async () => {
      setIsLoading(true);
      const res = await api.getDevices();
      if (res.ok) {
        setDevices(res.data);
      }
      setIsLoading(false);
    };
    fetchDevices();
  }, [api]);

  const getStatusColor = (status?: string) => {
    switch (status) {
      case 'OK':
        return 'text-green-500 bg-green-50';
      case 'WARNING':
        return 'text-yellow-500 bg-yellow-50';
      case 'CRITICAL':
        return 'text-red-500 bg-red-50';
      case 'OFFLINE':
        return 'text-gray-500 bg-gray-50';
      default:
        return 'text-gray-500 bg-gray-50';
    }
  };

  const getStatusIcon = (status?: string) => {
    switch (status) {
      case 'OK':
        return 'lucide:check-circle';
      case 'WARNING':
        return 'lucide:alert-circle';
      case 'CRITICAL':
        return 'lucide:x-circle';
      case 'OFFLINE':
        return 'lucide:power-off';
      default:
        return 'lucide:help-circle';
    }
  };

  if (isLoading) {
    return <Loader />;
  }

  return (
    <PageLayout className="space-y-4">
      <PageHeader>
        <div>
          <PageHeaderTitle>
            <H1>Devices Map</H1>
          </PageHeaderTitle>
          <H3>Monitor all your devices and their status</H3>
        </div>
      </PageHeader>

      <div className="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
        {devices.map(device => (
          <Card key={device.id} className={cn('flex flex-col gap-4', getStatusColor(device.status))}>
            <div className="flex items-start justify-between">
              <div className="flex-1">
                <h3 className="text-lg font-semibold">{device.name}</h3>
                <p className="text-sm text-gray-600">{device.description}</p>
              </div>
              <Icon icon={getStatusIcon(device.status)} className="size-6" />
            </div>

            <div className="space-y-2 text-sm">
              <div className="flex justify-between">
                <span className="text-gray-600">Type:</span>
                <span className="font-medium">{device.type}</span>
              </div>
              <div className="flex justify-between">
                <span className="text-gray-600">Status:</span>
                <span className="font-medium">{device.status || 'Unknown'}</span>
              </div>
              {device.criticalValue && (
                <div className="flex justify-between">
                  <span className="text-gray-600">Critical:</span>
                  <span className="font-medium">{device.criticalValue}</span>
                </div>
              )}
              {device.lowerValue && (
                <div className="flex justify-between">
                  <span className="text-gray-600">Lower:</span>
                  <span className="font-medium">{device.lowerValue}</span>
                </div>
              )}
              {device.lastChecked && (
                <div className="flex justify-between">
                  <span className="text-gray-600">Last Check:</span>
                  <span className="text-xs font-medium">
                    {new Date(device.lastChecked).toLocaleString()}
                  </span>
                </div>
              )}
            </div>
          </Card>
        ))}
      </div>

      {devices.length === 0 && (
        <Card className="p-12 text-center">
          <Icon icon="lucide:inbox" className="mx-auto size-12 text-gray-400" />
          <p className="mt-4 text-gray-600">No devices configured yet</p>
        </Card>
      )}
    </PageLayout>
  );
};
