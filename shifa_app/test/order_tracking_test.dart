import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/order.dart';

void main() {
  group('order tracking backend status mapping', () {
    test('pickup maps its five real stages in order', () {
      const statuses = [
        'pending',
        'confirmed',
        'preparing',
        'ready',
        'completed',
      ];
      expect(orderSteps(delivery: false), statuses);
      for (var i = 0; i < statuses.length; i++) {
        final state = orderTrackingState(status: statuses[i], delivery: false);
        expect(state.kind, OrderTrackingKind.inProgress, reason: statuses[i]);
        expect(state.currentStageIndex, i, reason: statuses[i]);
      }
    });

    test('delivery maps its five real stages in order', () {
      const statuses = [
        'pending',
        'confirmed',
        'preparing',
        'out_for_delivery',
        'completed',
      ];
      expect(orderSteps(delivery: true), statuses);
      for (var i = 0; i < statuses.length; i++) {
        final state = orderTrackingState(status: statuses[i], delivery: true);
        expect(state.kind, OrderTrackingKind.inProgress, reason: statuses[i]);
        expect(state.currentStageIndex, i, reason: statuses[i]);
      }
    });

    test(
      'prescription waiting and terminal statuses stay outside the five stages',
      () {
        expect(
          orderTrackingState(
            status: 'awaiting_prescription',
            delivery: false,
          ).kind,
          OrderTrackingKind.awaitingPrescription,
        );
        expect(
          orderTrackingState(status: 'rejected', delivery: true).kind,
          OrderTrackingKind.rejected,
        );
        expect(
          orderTrackingState(status: 'cancelled', delivery: false).kind,
          OrderTrackingKind.cancelled,
        );
        for (final status in [
          'awaiting_prescription',
          'rejected',
          'cancelled',
        ]) {
          expect(
            orderTrackingState(
              status: status,
              delivery: false,
            ).currentStageIndex,
            isNull,
          );
        }
      },
    );

    test(
      'unknown and fulfillment-incompatible stage statuses are unexpected',
      () {
        for (final status in ['unknown_status', '', 'out_for_delivery']) {
          expect(
            orderTrackingState(status: status, delivery: false).kind,
            OrderTrackingKind.unexpected,
            reason: 'pickup: $status',
          );
        }
        expect(
          orderTrackingState(status: 'ready', delivery: true).kind,
          OrderTrackingKind.unexpected,
        );
        expect(
          orderTrackingState(
            status: 'unknown_status',
            delivery: true,
          ).currentStageIndex,
          isNull,
        );
      },
    );
  });
}
